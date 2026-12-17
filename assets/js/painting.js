/* Page toile : tap sur l'image -> PhotoSwipe plein écran.
   Swipe entre toiles (URL synchronisée), à la fermeture on atterrit
   sur la page de la toile affichée. */
(function () {
  "use strict";
  var img = document.querySelector(".painting-img");
  if (!img) return;
  var base = location.pathname.replace(/\/\d{4}\/\d{2}\/\d{2}\/[^/]+\/?$/, "");
  var EMAIL = "annegaranse@gmail.com";
  img.style.cursor = "zoom-in";
  img.title = "Agrandir";

  function esc(s) {
    return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  }
  function fmtPrice(n) { return n == null ? "" : n.toLocaleString("fr-FR") + " €"; }

  img.addEventListener("click", function () {
    var css = document.createElement("link");
    css.rel = "stylesheet";
    css.href = "https://cdn.jsdelivr.net/npm/photoswipe@5/dist/photoswipe.css";
    document.head.appendChild(css);
    Promise.all([
      import("https://cdn.jsdelivr.net/npm/photoswipe@5/dist/photoswipe.esm.js"),
      fetch(base + "/assets/data/artworks.json").then(function (r) { return r.json(); })
    ]).then(function (results) {
      var PhotoSwipe = results[0].default;
      var items = results[1].items;
      var index = items.findIndex(function (i) { return i.url === location.pathname; });
      if (index < 0) index = 0;
      var startUrl = location.pathname;
      var dataSource = items.map(function (item) {
        var w = item.pxW || 1080;
        var h = item.pxH || Math.round(1080 * (item.heightCm || 1) / (item.widthCm || 1));
        var scale = Math.min(1, 1080 / Math.max(w, h));
        return { src: item.images["1080"], width: Math.round(w * scale),
                 height: Math.round(h * scale), alt: item.alt, item: item };
      });
      var pswp = new PhotoSwipe({
        dataSource: dataSource, index: index, bgOpacity: 1,
        showHideAnimationType: "fade", wheelToZoom: true,
        pinchToClose: true, closeOnVerticalDrag: true,
        paddingFn: function () { return { top: 56, bottom: 120, left: 0, right: 0 }; }
      });
      pswp.on("uiRegister", function () {
        pswp.ui.registerElement({
          name: "caption", order: 9, isButton: false, appendTo: "wrapper",
          onInit: function (el, pswp) {
            el.className = "pswp-caption";
            pswp.on("change", function () {
              var item = pswp.currSlide.data.item;
              var mail = "mailto:" + EMAIL + "?subject=" +
                encodeURIComponent("Renseignement — " + item.quote) +
                "&body=" + encodeURIComponent("Bonjour,\n\nJe me renseigne sur cette toile :\n" +
                  location.origin + item.url);
              el.innerHTML = '<div class="pswp-caption-inner">' +
                '<p class="pswp-quote">« ' + esc(item.quote) + ' »' +
                (item.quoteAuthor ? ' <span>— ' + esc(item.quoteAuthor) + "</span>" : "") + "</p>" +
                '<p class="pswp-meta">' + esc(item.medium) + " · " + esc(item.dimensionsLabel) +
                (item.priceEur ? " · <strong>" + fmtPrice(item.priceEur) + "</strong>"
                               : ' · <span class="badge-sold">Vendue</span>') + "</p>" +
                (item.priceEur ? '<a class="pswp-cta" href="' + mail +
                  '">Se renseigner / réserver</a>' : "") + "</div>";
            });
          }
        });
        pswp.ui.registerElement({
          name: "share", order: 8, isButton: true, appendTo: "bar",
          html: "Partager",
          onClick: function () {
            var item = pswp.currSlide.data.item;
            var data = { title: "Garanse — " + item.quote,
                         url: location.origin + item.url };
            if (navigator.share) navigator.share(data).catch(function () {});
            else if (navigator.clipboard) navigator.clipboard.writeText(data.url);
          }
        });
      });
      pswp.on("change", function () {
        var item = items[pswp.currIndex];
        if (item) history.replaceState({ viewer: pswp.currIndex }, "", item.url);
      });
      pswp.on("close", function () {
        var item = items[pswp.currIndex];
        if (item && item.url !== startUrl) location.href = item.url;
        else history.replaceState(null, "", startUrl);
      });
      pswp.init();
    }).catch(function () { /* CDN injoignable : la page toile reste */ });
  });
})();
