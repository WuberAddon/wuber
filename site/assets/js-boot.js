document.documentElement.classList.add("js");
setTimeout(function () {
  if (!window.WUBER_READY) {
    document.documentElement.classList.remove("js");
  }
}, 2500);
