/// Link público de reservas sobre la dirección donde está publicada la app.
String bookingLink(String slug) => Uri.base.resolve('/n/$slug/reservar').toString();
