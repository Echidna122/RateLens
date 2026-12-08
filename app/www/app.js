document.addEventListener('DOMContentLoaded', () => {
  const links = document.querySelectorAll('.nav-item');
  const activate = id => {
    links.forEach(link => {
      const active = link.id === `go_${id}`;
      link.classList.toggle('active', active);
      if (active) link.setAttribute('aria-current', 'page');
      else link.removeAttribute('aria-current');
    });
  };
  activate('overview');
  if (window.jQuery) {
    window.jQuery(document).on('shiny:inputchanged', event => {
      if (event.name === 'screen') {
        activate(event.value);
        window.scrollTo({top: 0, behavior: 'instant'});
      }
    });
  }
});
