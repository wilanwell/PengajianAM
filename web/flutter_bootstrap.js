{{flutter_js}}
{{flutter_build_config}}

window.addEventListener('flutter-first-frame', () => {
  document.getElementById('startup')?.remove();
}, { once: true });

_flutter.loader.load({
  config: { canvasKitBaseUrl: 'canvaskit/' },
}).catch(() => {
  const message = document.getElementById('startup-message');
  if (message) message.textContent = 'Aplikasi belum dapat dimuatkan. Sambungkan Internet dan cuba semula.';
  const button = document.createElement('button');
  button.textContent = 'Cuba semula';
  button.onclick = () => window.location.reload();
  document.getElementById('startup')?.appendChild(button);
});
