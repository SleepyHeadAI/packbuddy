// Saved theme choice before first paint; without one the OS preference applies (CSS media query).
try {
  var t = localStorage.getItem('pb-admin-theme');
  if (t === 'light' || t === 'dark') document.documentElement.dataset.theme = t;
} catch (e) { /* storage blocked: follow the OS */ }
