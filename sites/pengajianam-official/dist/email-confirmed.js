(() => {
  const state = document.documentElement.dataset.confirmationState;
  const title = document.getElementById('confirmation-title');
  const message = document.getElementById('confirmation-message');
  const help = document.getElementById('confirmation-help');

  if (state === 'complete') {
    title.textContent = 'Pengesahan e-mel selesai';
    message.textContent = 'Terima kasih. Buka aplikasi untuk meneruskan pembelajaran anda.';
  } else if (state === 'expired' || state === 'error') {
    title.textContent = state === 'expired' ?
      'Pautan tamat tempoh atau sudah digunakan' : 'Pautan tidak dapat disahkan';
    message.textContent = 'Cuba log masuk dalam aplikasi dahulu. Jika pautan ini pernah berjaya digunakan, e-mel anda mungkin sudah disahkan.';
    help.textContent = 'Jika aplikasi masih menyatakan e-mel belum disahkan, hubungi sokongan untuk mendapatkan pautan pengesahan baharu. Jangan kongsi kata laluan anda.';
  }
})();
