import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../session.dart';

Stream<List<T>> _watch<T>(Ref ref, String sub, T Function(String, Map<String, dynamic>) f) {
  final bizId = ref.watch(currentBizIdProvider);
  if (bizId == null) return Stream.value(const []);
  return bizRef(bizId).collection(sub).snapshots().map((q) => q.docs.map((d) => f(d.id, d.data())).toList());
}

final servicesProvider = StreamProvider<List<Service>>(
  (ref) => _watch(ref, 'services', Service.fromMap).map((l) => l..sort((a, b) => a.price.compareTo(b.price))),
);

final addonsProvider = StreamProvider<List<Addon>>(
  (ref) => _watch(ref, 'addons', Addon.fromMap).map((l) => l..sort((a, b) => a.name.compareTo(b.name))),
);

final staffProvider = StreamProvider<List<StaffMember>>(
  (ref) => _watch(ref, 'staff', StaffMember.fromMap).map((l) => l..sort((a, b) => a.id.compareTo(b.id))),
);

final exceptionsProvider = StreamProvider<List<ScheduleException>>(
  (ref) => _watch(ref, 'scheduleExceptions', ScheduleException.fromMap).map((l) => l..sort((a, b) => a.date.compareTo(b.date))),
);

class CatalogRepo {
  CatalogRepo(this.bizId);
  final String bizId;

  Future<void> saveService(Service s, {bool isNew = false}) {
    final col = bizRef(bizId).collection('services');
    return (isNew ? col.doc() : col.doc(s.id)).set(s.toMap());
  }

  Future<void> deleteService(String id) => bizRef(bizId).collection('services').doc(id).delete();

  Future<void> toggleService(Service s) =>
      bizRef(bizId).collection('services').doc(s.id).update({'active': !s.active});

  Future<void> saveAddon(Addon a, {bool isNew = false}) {
    final col = bizRef(bizId).collection('addons');
    return (isNew ? col.doc() : col.doc(a.id)).set(a.toMap());
  }

  Future<void> deleteAddon(String id) => bizRef(bizId).collection('addons').doc(id).delete();

  Future<void> saveStaff(StaffMember s, {bool isNew = false}) {
    final col = bizRef(bizId).collection('staff');
    return (isNew ? col.doc() : col.doc(s.id)).set(s.toMap());
  }

  Future<void> saveException(ScheduleException e, {bool isNew = false}) {
    final col = bizRef(bizId).collection('scheduleExceptions');
    return (isNew ? col.doc() : col.doc(e.id)).set(e.toMap());
  }

  Future<void> deleteException(String id) => bizRef(bizId).collection('scheduleExceptions').doc(id).delete();

  Future<void> updateBusiness(Map<String, dynamic> data) => bizRef(bizId).update(data);
}

/// platform/config: categorías con días de sugerencia por defecto (lo define el super-admin).
final platformConfigProvider = StreamProvider<Map<String, dynamic>>(
  (ref) => db.doc('platform/config').snapshots().map((s) => s.data() ?? const {}),
);

/// Días por defecto de la categoría del negocio actual.
final categoryRebookDaysProvider = Provider<int?>((ref) {
  final cfg = ref.watch(platformConfigProvider).value;
  final cat = ref.watch(businessProvider).value?.category;
  final m = (cfg?['categories'] as Map?)?[cat] as Map?;
  final v = m?['rebookDays'];
  return v is num ? v.toInt() : null;
});
