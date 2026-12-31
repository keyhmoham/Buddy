// Persian unless the address says ?lang=en; the button changes it, and the links between these pages keep it.
(function () {
  var root = document.documentElement;
  var button = document.getElementById('lang');
  var texts = [].slice.call(document.querySelectorAll('[data-en]'));
  var links = [].slice.call(document.querySelectorAll('footer a, .brand'));
  links.forEach(function (a) { a.setAttribute('data-to', a.getAttribute('href')); });
  var titles = { fa: document.querySelector('article[lang=fa] h1').textContent, en: document.querySelector('article[lang=en] h1').textContent };
  function set(lang) {
    root.lang = lang;
    root.dir = lang === 'fa' ? 'rtl' : 'ltr';
    root.setAttribute('data-lang', lang);
    texts.forEach(function (e) { e.textContent = e.getAttribute('data-' + lang); });
    links.forEach(function (a) {
      // The way home carries no query: with one, the landing host sends the request on to the app.
      if (a.className !== 'brand') a.setAttribute('href', a.getAttribute('data-to') + (lang === 'en' ? '?lang=en' : ''));
    });
    button.textContent = lang === 'fa' ? 'English' : 'فارسی';
    document.title = titles[lang] + ' · ' + (lang === 'fa' ? 'طوطی' : 'Tooti');
  }
  set(/[?&]lang=en\b/.test(location.search) ? 'en' : 'fa');
  button.addEventListener('click', function () {
    var lang = root.lang === 'fa' ? 'en' : 'fa';
    history.replaceState(null, '', location.pathname + (lang === 'en' ? '?lang=en' : '') + location.hash);
    set(lang);
  });
})();
