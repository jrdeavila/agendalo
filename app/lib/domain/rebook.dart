/// Días hasta sugerir volver a agendar, por prioridad:
/// elección del cliente > servicio > negocio > categoría (plataforma) > 30.
int rebookDaysFor({int? clientChoice, int? serviceDays, int? businessDays, int? categoryDays}) =>
    clientChoice ?? serviceDays ?? businessDays ?? categoryDays ?? 30;

DateTime nextSuggestedAt(DateTime visit, int days) => visit.add(Duration(days: days));

/// ¿Toca recordarle hoy? (o ya se pasó y nadie le ha escrito)
bool isDueForReminder({required DateTime? nextSuggestedAt, required bool reminderSent, required String? channel, required DateTime now}) {
  if (channel == 'whatsapp_pending') return true;
  if (nextSuggestedAt == null || reminderSent) return false;
  return !nextSuggestedAt.isAfter(now);
}
