// Home page: show 12 of the XML elements in the hero, picked at random on each visit.
// Without JavaScript, the first 12 show.
(function () {
  var cloud = document.querySelector(".tag-cloud");
  if (!cloud) return;
  var tags = Array.prototype.slice.call(cloud.querySelectorAll(".xtag"));
  for (var i = tags.length - 1; i > 0; i--) {
    var j = Math.floor(Math.random() * (i + 1)), t = tags[i]; tags[i] = tags[j]; tags[j] = t;
  }
  tags.forEach(function (el, n) { el.hidden = n >= 12; cloud.appendChild(el); });
})();
