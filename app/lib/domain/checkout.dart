import '../data/models/models.dart';

/// Totales de un cobro: servicios + extras de catálogo + extras libres.
class CheckoutTotals {
  const CheckoutTotals({required this.services, required this.addons, required this.custom});
  final int services;
  final int addons;
  final int custom;

  int get extras => addons + custom;
  int get total => services + addons + custom;
}

CheckoutTotals computeTotals({
  required List<Service> services,
  required List<AddonLine> addons,
  required List<ExtraLine> custom,
}) =>
    CheckoutTotals(
      services: services.fold(0, (t, s) => t + s.price),
      addons: addons.fold(0, (t, a) => t + a.price),
      custom: custom.where((e) => e.price > 0).fold(0, (t, e) => t + e.price),
    );

/// Duración total: servicios + minutos extra de los adicionales.
int totalDuration(List<Service> services, List<AddonLine> addons) =>
    services.fold<int>(0, (t, s) => t + s.duration) + addons.fold<int>(0, (t, a) => t + a.extraMinutes);
