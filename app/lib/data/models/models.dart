import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelos simples con fromMap/toMap (sin generación de código).

DateTime? _ts(Object? v) => v is Timestamp ? v.toDate() : (v is DateTime ? v : null);
int _int(Object? v, [int d = 0]) => v is num ? v.toInt() : d;
List<String> _strs(Object? v) => v is List ? v.map((e) => '$e').toList() : const [];
Map<String, num> _nums(Object? v) =>
    v is Map ? {for (final e in v.entries) '${e.key}': (e.value is num ? e.value as num : 0)} : {};

/// Bloque horario en minutos del día (09:00 → 540).
class TimeBlock {
  const TimeBlock(this.start, this.end);
  final int start;
  final int end;

  static int parse(String hhmm) {
    final p = hhmm.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  static String fmt(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  factory TimeBlock.fromMap(Map<String, dynamic> m) => TimeBlock(parse(m['start'] as String), parse(m['end'] as String));
  Map<String, dynamic> toMap() => {'start': fmt(start), 'end': fmt(end)};

  int get minutes => end - start;

  @override
  bool operator ==(Object other) => other is TimeBlock && other.start == start && other.end == end;
  @override
  int get hashCode => Object.hash(start, end);
}

const weekdayKeys = ['lun', 'mar', 'mie', 'jue', 'vie', 'sab', 'dom'];
const weekdayLabels = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

/// Días de prueba desde el registro (mismo valor en firestore.rules).
const trialDays = 15;

class Business {
  const Business({
    required this.id,
    required this.name,
    required this.slug,
    this.category = 'barberia',
    this.whatsapp,
    this.address,
    this.status = 'trial',
    this.createdAt,
    this.rebookOptions = const [7, 15, 21, 30],
    this.rebookDaysOverride,
    this.logo,
  });

  final String id;
  final String name;
  final String slug;
  final String? logo; // URL de Cloudinary
  final String category;
  final String? whatsapp;
  final String? address;
  final String status;
  final DateTime? createdAt;

  DateTime? get trialEndsAt => createdAt?.add(const Duration(days: trialDays));

  /// Sin fecha (escritura aún sin confirmar por el servidor) la prueba no se da por vencida.
  bool trialExpired([DateTime? now]) =>
      status == 'trial' && (trialEndsAt?.isBefore(now ?? DateTime.now()) ?? false);

  /// Días que quedan, redondeando hacia arriba: el último día cuenta como 1.
  int trialDaysLeft([DateTime? now]) {
    final end = trialEndsAt;
    if (end == null) return trialDays;
    final left = end.difference(now ?? DateTime.now()).inSeconds;
    return left <= 0 ? 0 : (left / Duration.secondsPerDay).ceil();
  }

  /// Suspendido por la plataforma o con la prueba vencida.
  bool blocked([DateTime? now]) => status == 'suspended' || trialExpired(now);

  final List<int> rebookOptions;
  final int? rebookDaysOverride;

  factory Business.fromMap(String id, Map<String, dynamic> m) => Business(
        id: id,
        name: m['name'] as String? ?? 'Mi negocio',
        slug: m['slug'] as String? ?? id,
        category: m['category'] as String? ?? 'barberia',
        whatsapp: m['whatsapp'] as String?,
        address: m['address'] as String?,
        status: m['status'] as String? ?? 'trial',
        createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
        rebookOptions: (m['rebookOptions'] as List?)?.map((e) => _int(e)).toList() ?? const [7, 15, 21, 30],
        rebookDaysOverride: m['rebookDaysOverride'] is num ? _int(m['rebookDaysOverride']) : null,
        logo: m['logo'] as String?,
      );
}

class StaffMember {
  const StaffMember({
    required this.id,
    required this.name,
    this.serviceIds = const [],
    this.active = true,
    this.weekly = const {},
    this.role = 'Barbero',
    this.photo,
  });

  final String id;
  final String name;
  final String? photo; // URL de Cloudinary
  final List<String> serviceIds;
  final bool active;
  final String role;

  /// lun..dom → bloques
  final Map<String, List<TimeBlock>> weekly;

  String get firstName => name.split(' ').first;

  factory StaffMember.fromMap(String id, Map<String, dynamic> m) {
    final ws = (m['weeklySchedule'] as Map?) ?? {};
    return StaffMember(
      id: id,
      name: m['name'] as String? ?? 'Profesional',
      serviceIds: _strs(m['serviceIds']),
      active: m['active'] as bool? ?? true,
      role: m['role'] as String? ?? 'Barbero',
      photo: m['photo'] as String?,
      weekly: {
        for (final k in weekdayKeys)
          k: ((ws[k] as List?) ?? const []).map((b) => TimeBlock.fromMap(Map<String, dynamic>.from(b as Map))).toList(),
      },
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'serviceIds': serviceIds,
        'active': active,
        'role': role,
        'photo': photo,
        'weeklySchedule': {for (final k in weekdayKeys) k: (weekly[k] ?? const []).map((b) => b.toMap()).toList()},
      };

  /// `photo: () => null` para quitar la foto.
  StaffMember copyWith({String? name, List<String>? serviceIds, bool? active, Map<String, List<TimeBlock>>? weekly, String? role, String? Function()? photo}) =>
      StaffMember(
        id: id,
        name: name ?? this.name,
        photo: photo != null ? photo() : this.photo,
        serviceIds: serviceIds ?? this.serviceIds,
        active: active ?? this.active,
        weekly: weekly ?? this.weekly,
        role: role ?? this.role,
      );
}

class ScheduleException {
  const ScheduleException({
    required this.id,
    required this.date,
    this.staffId,
    this.closed = true,
    this.blocks = const [],
    this.label = '',
  });

  final String id;
  final String date; // yyyy-MM-dd (Colombia)
  final String? staffId; // null = todo el negocio
  final bool closed;
  final List<TimeBlock> blocks;
  final String label;

  factory ScheduleException.fromMap(String id, Map<String, dynamic> m) => ScheduleException(
        id: id,
        date: m['date'] as String,
        staffId: m['staffId'] as String?,
        closed: m['closed'] as bool? ?? true,
        blocks: ((m['blocks'] as List?) ?? const [])
            .map((b) => TimeBlock.fromMap(Map<String, dynamic>.from(b as Map)))
            .toList(),
        label: m['label'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {
        'date': date,
        'staffId': staffId,
        'closed': closed,
        'blocks': blocks.map((b) => b.toMap()).toList(),
        'label': label,
      };
}

class Service {
  const Service({
    required this.id,
    required this.name,
    required this.price,
    required this.duration,
    this.rebookDays,
    this.active = true,
    this.photo,
    this.description = '',
  });

  final String id;
  final String name;
  final int price;
  final int duration; // minutos
  final int? rebookDays;
  final bool active;
  final String? photo; // id o URL de Cloudinary (ver core/media/cloudinary.dart)
  final String description;

  factory Service.fromMap(String id, Map<String, dynamic> m) => Service(
        id: id,
        name: m['name'] as String? ?? 'Servicio',
        price: _int(m['price']),
        duration: _int(m['duration'], 30),
        rebookDays: m['rebookDays'] is num ? _int(m['rebookDays']) : null,
        active: m['active'] as bool? ?? true,
        photo: m['photo'] as String?,
        description: m['description'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'price': price,
        'duration': duration,
        'rebookDays': rebookDays,
        'active': active,
        'photo': photo,
        'description': description,
      };
}

class Addon {
  const Addon({required this.id, required this.name, required this.price, this.extraMinutes = 0, this.active = true});
  final String id;
  final String name;
  final int price;
  final int extraMinutes;
  final bool active;

  factory Addon.fromMap(String id, Map<String, dynamic> m) => Addon(
        id: id,
        name: m['name'] as String? ?? 'Extra',
        price: _int(m['price']),
        extraMinutes: _int(m['extraMinutes']),
        active: m['active'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {'name': name, 'price': price, 'extraMinutes': extraMinutes, 'active': active};
  Map<String, dynamic> toLine() => {'id': id, 'name': name, 'price': price, 'extraMinutes': extraMinutes};
}

class Client {
  const Client({
    required this.id,
    required this.name,
    required this.phone,
    this.notes = '',
    this.preferences = '',
    this.visitCount = 0,
    this.totalSpent = 0,
    this.noShows = 0,
    this.lastVisitAt,
    this.nextSuggestedAt,
    this.rebookReminderSent = false,
    this.rebookChannel,
    this.lastServiceId,
    this.lastServiceName,
    this.linkedUid,
    this.createdAt,
    this.preferredRebookDays,
  });

  final String id; // dígitos del teléfono (573001234567)
  final String name;
  final String phone; // +57…
  final String notes;
  final String preferences;
  final int visitCount;
  final int totalSpent;
  final int noShows;
  final DateTime? lastVisitAt;
  final DateTime? nextSuggestedAt;
  final bool rebookReminderSent;
  final String? rebookChannel;
  final String? lastServiceId;
  final String? lastServiceName;
  final String? linkedUid;
  final DateTime? createdAt;
  final int? preferredRebookDays;

  /// Nuevo (≤1 visita) · Frecuente (2–7) · VIP (8+ o > $ 600.000)
  String get tier => visitCount >= 8 || totalSpent >= 600000 ? 'VIP' : (visitCount >= 2 ? 'Frecuente' : 'Nuevo');

  factory Client.fromMap(String id, Map<String, dynamic> m) => Client(
        id: id,
        name: m['name'] as String? ?? 'Cliente',
        phone: m['phone'] as String? ?? '+$id',
        notes: m['notes'] as String? ?? '',
        preferences: m['preferences'] as String? ?? '',
        visitCount: _int(m['visitCount']),
        totalSpent: _int(m['totalSpent']),
        noShows: _int(m['noShows']),
        lastVisitAt: _ts(m['lastVisitAt']),
        nextSuggestedAt: _ts(m['nextSuggestedAt']),
        rebookReminderSent: m['rebookReminderSent'] as bool? ?? false,
        rebookChannel: m['rebookChannel'] as String?,
        lastServiceId: m['lastServiceId'] as String?,
        lastServiceName: m['lastServiceName'] as String?,
        linkedUid: m['linkedUid'] as String?,
        createdAt: _ts(m['createdAt']),
        preferredRebookDays: m['preferredRebookDays'] is num ? _int(m['preferredRebookDays']) : null,
      );
}

class AddonLine {
  const AddonLine({required this.id, required this.name, required this.price, this.extraMinutes = 0});
  final String id;
  final String name;
  final int price;
  final int extraMinutes;

  factory AddonLine.fromMap(Map<String, dynamic> m) => AddonLine(
        id: m['id'] as String? ?? '',
        name: m['name'] as String? ?? '',
        price: _int(m['price']),
        extraMinutes: _int(m['extraMinutes']),
      );
  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'price': price, 'extraMinutes': extraMinutes};
}

class ExtraLine {
  const ExtraLine(this.desc, this.price);
  final String desc;
  final int price;
  factory ExtraLine.fromMap(Map<String, dynamic> m) => ExtraLine(m['desc'] as String? ?? '', _int(m['price']));
  Map<String, dynamic> toMap() => {'desc': desc, 'price': price};
}

enum ApptStatus {
  pendiente('Por confirmar'),
  confirmada('Confirmada'),
  completada('Atendida'),
  cancelada('Cancelada'),
  noAsistio('No asistió');

  const ApptStatus(this.label);
  final String label;

  String get key => this == ApptStatus.noAsistio ? 'no_asistio' : name;
  static ApptStatus parse(String? s) =>
      s == 'no_asistio' ? ApptStatus.noAsistio : ApptStatus.values.firstWhere((v) => v.name == s, orElse: () => ApptStatus.pendiente);

  bool get isOpen => this == pendiente || this == confirmada;
}

const paymentMethods = {
  'efectivo': 'Efectivo',
  'nequi': 'Nequi',
  'daviplata': 'Daviplata',
  'transferencia': 'Transferencia',
  'tarjeta': 'Tarjeta',
};

class Appointment {
  const Appointment({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.clientPhone,
    required this.staffId,
    required this.staffName,
    required this.serviceIds,
    required this.serviceNames,
    required this.start,
    required this.end,
    required this.status,
    this.source = 'panel',
    this.addons = const [],
    this.customExtras = const [],
    this.total = 0,
    this.paymentMethod,
    this.paidAmount,
    this.completedAt,
    this.clientUid,
    this.notes = '',
    this.reminder24hSent = false,
    this.reminder2hSent = false,
    this.reminder24hPush,
    this.reminder2hPush,
    this.whatsappReminderAt,
  });

  final String id;
  final String clientId;
  final String clientName;
  final String clientPhone;
  final String staffId;
  final String staffName;
  final List<String> serviceIds;
  final List<String> serviceNames;
  final DateTime start;
  final DateTime end;
  final ApptStatus status;
  final String source;
  final List<AddonLine> addons;
  final List<ExtraLine> customExtras;
  final int total;
  final String? paymentMethod;
  final int? paidAmount;
  final DateTime? completedAt;
  final String? clientUid;
  final String notes;
  final bool reminder24hSent;
  final bool reminder2hSent;

  /// Lo que hizo el cron con cada aviso: `enviado` | `sin_push` (null = aún no le tocaba).
  final String? reminder24hPush;
  final String? reminder2hPush;
  final DateTime? whatsappReminderAt;

  bool get pushDelivered => reminder24hPush == 'enviado' || reminder2hPush == 'enviado';

  int get minutes => end.difference(start).inMinutes;
  String get servicesLabel => serviceNames.join(' + ');

  factory Appointment.fromMap(String id, Map<String, dynamic> m) {
    final pay = m['payment'] as Map?;
    return Appointment(
      id: id,
      clientId: m['clientId'] as String? ?? '',
      clientName: m['clientName'] as String? ?? 'Cliente',
      clientPhone: m['clientPhone'] as String? ?? '',
      staffId: m['staffId'] as String? ?? '',
      staffName: m['staffName'] as String? ?? '',
      serviceIds: _strs(m['serviceIds']),
      serviceNames: _strs(m['serviceNames']),
      start: _ts(m['start']) ?? DateTime.now(),
      end: _ts(m['end']) ?? DateTime.now(),
      status: ApptStatus.parse(m['status'] as String?),
      source: m['source'] as String? ?? 'panel',
      addons: ((m['addons'] as List?) ?? const [])
          .map((e) => AddonLine.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      customExtras: ((m['customExtras'] as List?) ?? const [])
          .map((e) => ExtraLine.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      total: _int(m['total']),
      paymentMethod: pay?['method'] as String?,
      paidAmount: pay == null ? null : _int(pay['amount']),
      completedAt: _ts(m['completedAt']),
      clientUid: m['clientUid'] as String?,
      notes: m['notes'] as String? ?? '',
      reminder24hSent: m['reminder24hSent'] as bool? ?? false,
      reminder2hSent: m['reminder2hSent'] as bool? ?? false,
      reminder24hPush: m['reminder24hPush'] as String?,
      reminder2hPush: m['reminder2hPush'] as String?,
      whatsappReminderAt: _ts(m['whatsappReminderAt']),
    );
  }
}

class DailySummary {
  const DailySummary({
    required this.date,
    this.income = 0,
    this.appointments = 0,
    this.noShows = 0,
    this.extras = 0,
    this.byMethod = const {},
    this.byStaff = const {},
    this.byService = const {},
  });

  final String date;
  final int income;
  final int appointments;
  final int noShows;
  final int extras;
  final Map<String, num> byMethod;
  final Map<String, num> byStaff;
  final Map<String, num> byService; // ingresos por servicio

  factory DailySummary.fromMap(String id, Map<String, dynamic> m) => DailySummary(
        date: id,
        income: _int(m['income']),
        appointments: _int(m['appointments']),
        noShows: _int(m['noShows']),
        extras: _int(m['extras']),
        byMethod: _nums(m['byMethod']),
        byStaff: _nums(m['byStaff']),
        byService: _nums(m['byService']),
      );
}
