# Génère /assets/data/artworks.json (unique, minifié) au build.
#
# Contrat de données : les posts historiques ne sont jamais modifiés.
# Schéma YAML réel : title (citation), title_author, date, technique,
# dimensions ("70x100" ou "Rond diamètre 40"), price (absent = vendue),
# image (nom de fichier), author, tags (couleurs).
# Clés optionnelles acceptées : statut (disponible|reservee|vendue, prime
# sur la dérivation par le prix), detail_image, titre.
# Aucune notion de série : les tags non-couleur sont ignorés comme facette
# (ils restent cherchables via searchText).

require "json"

module Garanse
  # Couleurs reconnues comme facette (slug normalisé sans accents).
  # Vocabulaire réel des tags (17/12/2026) : Bleu Jaune Orange Vert Rouge
  # Rose Marron Gris Violet Blanc Noir (+ variantes minuscules normalisées).
  # "Marines" (50 posts) est un thème, pas une couleur : ignoré comme
  # facette, reste cherchable via searchText.
  COLORS = %w[blanc noir gris marron rouge orange jaune vert bleu violet rose].freeze

  module_function

  def normalize(str)
    str.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase
       .gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
  end

  def search_normalize(str)
    str.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase
       .gsub(/\s+/, " ").strip
  end

  # Formats réels du catalogue (vérifiés 17/12/2026, 530 posts) :
  # "70x100", "40x40 3D", "25x45 avec le cadre", "3x30x60" (épaisseur),
  # ronds : "Rond diamètre 40", "Diam 50", "diam 50", "O50", "O60", "O30"
  # (~40 toiles rondes), "Ovale 40x50" (1).
  # Retourne [largeur, hauteur, rond].
  def parse_dimensions(raw)
    s = raw.to_s.strip
    if (m = s.match(/(?:rond|diam(?:ètre)?)\D*?(\d+(?:[.,]\d+)?)/i)) ||
       (m = s.match(/\AO\s?(\d+(?:[.,]\d+)?)\z/i))
      d = m[1].tr(",", ".").to_f
      [d, d, true]
    elsif (m = s.match(/(\d+(?:[.,]\d+)?)\s*[x×]\s*(\d+(?:[.,]\d+)?)(?:\s*[x×]\s*(\d+(?:[.,]\d+)?))?/i))
      # "3x30x60" : le premier nombre est l'épaisseur, garder les deux derniers.
      if m[3]
        [m[2].tr(",", ".").to_f, m[3].tr(",", ".").to_f, false]
      else
        [m[1].tr(",", ".").to_f, m[2].tr(",", ".").to_f, false]
      end
    else
      [nil, nil, false]
    end
  end

  def oval?(raw)
    raw.to_s.strip.match?(/ovale/i)
  end

  def fmt_num(n)
    return nil if n.nil?

    n == n.to_i ? n.to_i : n
  end

  def orientation(w, h, round, oval = false)
    return "rond" if round
    return "ovale" if oval
    return nil if w.nil? || h.nil?
    return "carre" if w == h

    w < h ? "portrait" : "paysage"
  end

  def size_bucket(w, h)
    return nil if w.nil? || h.nil?

    max = [w, h].max
    return "petit" if max <= 40
    return "moyen" if max <= 75

    "grand"
  end

  def price_bucket(price)
    return nil if price.nil?
    return "jusqua-300" if price <= 300
    return "301-700" if price <= 700

    "plus-700"
  end

  # Dimensions pixels réelles d'un JPEG/PNG, sans dépendance externe.
  def image_size(path)
    return nil unless File.file?(path)

    File.open(path, "rb") do |f|
      head = f.read(24)
      return nil if head.nil? || head.bytesize < 10

      if head.start_with?("\x89PNG".b)
        return head[16, 8].unpack("NN")
      end
      return nil unless head.start_with?("\xFF\xD8".b)

      orientation = nil
      f.rewind
      f.read(2)
      loop do
        byte = f.read(1)
        return nil if byte.nil?
        next unless byte == "\xFF".b

        marker = f.read(1)&.ord
        return nil if marker.nil?
        next if marker == 0xD8 || (0xD0..0xD7).cover?(marker)

        len = f.read(2)&.unpack1("n")
        return nil if len.nil? || len < 2

        if marker == 0xE1 # APP1 : orientation EXIF éventuelle
          data = f.read(len - 2)
          if data && data.start_with?("Exif\x00\x00".b)
            tiff = data[6..]
            endian = tiff[0, 2] == "II".b ? "v" : "n"
            ifd_off = tiff[4, 4].unpack1(endian == "v" ? "V" : "N")
            count = tiff[ifd_off, 2].unpack1(endian)
            count.times do |i|
              entry = tiff[ifd_off + 2 + i * 12, 12]
              next unless entry && entry[0, 2].unpack1(endian) == 0x0112

              orientation = entry[8, 2].unpack1(endian)
              break
            end
          end
          next
        end
        if (0xC0..0xCF).cover?(marker) && ![0xC4, 0xC8, 0xCC].include?(marker)
          data = f.read(5)
          h, w = data[1, 4].unpack("nn")
          # Orientations 5-8 : image tournée de 90°, ratio inversé
          # (les déclinaisons sont générées après exif_transpose).
          return (5..8).cover?(orientation) ? [h, w] : [w, h]
        end
        f.seek(len - 2, IO::SEEK_CUR)
      end
    end
  rescue StandardError
    nil
  end

  class ArtworksJsonGenerator < Jekyll::Generator
    safe true
    priority :low

    def generate(site)
      sizes = site.config["image_sizes"] || [240, 360, 480, 720, 1080]
      baseurl = site.config["baseurl"].to_s
      fullsize_dir = File.join(site.source, "assets", "images", "fullsize")

      items = site.posts.docs.sort_by { |d| d.date }.reverse.map do |doc|
        data = doc.data
        w, h, round = Garanse.parse_dimensions(data["dimensions"])
        price = data["price"]
        price = price.to_i if price.is_a?(Numeric) || price.to_s.match?(/\A\d+\z/)
        price = nil if price.nil? || (price.is_a?(Numeric) && price <= 0)

        status = data["statut"].to_s.strip.downcase
        status = Garanse.normalize(status)
        status = nil unless %w[disponible reservee vendue].include?(status)
        # Arbitrage Hugo : prix absent/nul = vendue (sauf statut explicite).
        status ||= price.nil? ? "vendue" : "disponible"

        tags = Array(data["tags"]).map { |t| Garanse.normalize(t) }.reject(&:empty?)
        colors = tags & Garanse::COLORS

        image = data["image"].to_s.strip
        orig_stem = File.basename(image, File.extname(image))
        stem = orig_stem.downcase
        px = nil
        unless stem.empty?
          Dir.glob(File.join(fullsize_dir, "*")).each do |path|
            base = File.basename(path, File.extname(path))
            px ||= Garanse.image_size(path) if base.downcase == stem
          end
        end

        images = {}
        sizes.each do |size|
          images[size.to_s] = "#{baseurl}/assets/images/#{size}/#{stem}.jpg"
        end

        dim_label = round ? "Rond, diamètre #{Garanse.fmt_num(w)} cm"
                          : (w && h ? "#{Garanse.fmt_num(w)}×#{Garanse.fmt_num(h)} cm" : data["dimensions"].to_s)

        item = {
          "id" => doc.basename_without_ext,
          "slug" => doc.data["slug"] || File.basename(doc.url),
          "url" => "#{baseurl}#{doc.url}",
          "date" => doc.date.strftime("%Y-%m-%d"),
          "year" => doc.date.year,
          "quote" => data["title"].to_s.strip,
          "quoteAuthor" => data["title_author"].to_s.strip,
          "medium" => (data["technique"] || "Huile sur toile").to_s.strip,
          "dimensions" => data["dimensions"].to_s.strip,
          "dimensionsLabel" => dim_label,
          "widthCm" => Garanse.fmt_num(w),
          "heightCm" => Garanse.fmt_num(h),
          "round" => round,
          "orientation" => Garanse.orientation(w, h, round, Garanse.oval?(data["dimensions"])),
          "sizeBucket" => Garanse.size_bucket(w, h),
          "priceEur" => price,
          "priceBucket" => Garanse.price_bucket(price),
          "status" => status,
          "colors" => colors,
          "image" => stem,
          "pxW" => px && px[0],
          "pxH" => px && px[1],
          "images" => images,
          "alt" => "Peinture #{(data['technique'] || 'à l’huile sur toile').to_s.downcase}, " \
                   "#{dim_label}#{colors.empty? ? '' : ", tons #{colors.join(' et ')}"}"
        }
        item["searchText"] = Garanse.search_normalize(
          [item["quote"], item["quoteAuthor"], item["medium"], colors.join(" "),
           tags.join(" "), dim_label, item["year"], status].join(" ")
        )
        item
      end

      facets = {
        "couleurs" => items.flat_map { |i| i["colors"] }.uniq.sort,
        "formats" => %w[petit moyen grand carre portrait paysage rond ovale],
        "prix" => %w[jusqua-300 301-700 plus-700],
        "dispo" => %w[disponible vendue]
      }

      payload = {
        "generatedAt" => Time.now.utc.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "total" => items.length,
        "facets" => facets,
        "items" => items
      }

      page = Jekyll::PageWithoutAFile.new(site, site.source, "assets/data", "artworks.json")
      page.content = JSON.generate(payload) # minifié
      page.data["layout"] = nil
      page.data["sitemap"] = false
      site.pages << page
    end
  end
end
