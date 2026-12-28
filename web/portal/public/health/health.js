// Hash links keep each showcase section directly shareable.
const themeKey = "healthflow_portal_theme";
const root = document.documentElement;
const theme = document.querySelector("#themeToggle");
function changeTheme(mode) {
  root.dataset.bsTheme = mode;
  theme.textContent = mode === "dark" ? "Giao diện sáng" : "Giao diện tối";
  theme.setAttribute("aria-pressed", String(mode === "dark"));
}
try {
  changeTheme(localStorage.getItem(themeKey) === "dark" ? "dark" : "light");
} catch {
  changeTheme("light");
}
theme.onclick = () => {
  changeTheme(root.dataset.bsTheme === "dark" ? "light" : "dark");
  try {
    localStorage.setItem(themeKey, root.dataset.bsTheme);
  } catch {}
};

const panels = [...document.querySelectorAll("main > section")];
const links = [...document.querySelectorAll("#healthTabs a")];
function showPanel() {
  const active = panels.find((panel) => "#" + panel.id === location.hash) || panels[0];
  for (const panel of panels) panel.hidden = panel !== active;
  for (const link of links) {
    link.classList.toggle("active", link.hash === "#" + active.id);
    if (link.hash === "#" + active.id) link.setAttribute("aria-current", "page");
    else link.removeAttribute("aria-current");
  }
  if (location.hash === "#top" || !location.hash) window.scrollTo(0, 0);
  else {
    active.querySelector("h2").focus({ preventScroll: true });
    const tabs = document.querySelector("#healthTabs");
    window.scrollTo({
      top:
        window.scrollY +
        tabs.getBoundingClientRect().top -
        document.querySelector(".hf-navbar").offsetHeight -
        16,
      behavior: "instant",
    });
  }
}
window.addEventListener("hashchange", showPanel);
document.addEventListener("click", (event) => {
  const a = event.target.closest('a[href^="#"]');
  if (a && a.closest("#mainNav")) {
    window.bootstrap?.Collapse.getInstance(document.querySelector("#mainNav"))?.hide();
  }
  if (a && a.hash === location.hash) {
    event.preventDefault();
    showPanel();
  }
});
showPanel();
