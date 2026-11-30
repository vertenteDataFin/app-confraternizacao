import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DateTimeUtils {
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('dd/MM/yyyy HH:mm');
  static final DateFormat _monthYearFormat = DateFormat('MMMM / yyyy', 'pt_BR');
  static final DateFormat _isoDateFormat = DateFormat('yyyy-MM-dd');

  /// Formata DateTime para "Mês / Ano" (ex: "Agosto / 2026")
  static String formatMonthYear(DateTime date) {
    return _monthYearFormat.format(date);
  }

  /// Formata DateTime para DD/MM/YYYY
  static String formatDate(DateTime date) {
    return _dateFormat.format(date);
  }

  /// Formata DateTime para YYYY-MM-DD para armazenamento
  static String toIsoDate(DateTime date) {
    return _isoDateFormat.format(date);
  }

  /// Converte string YYYY-MM-DD para DD/MM/YYYY
  static String formatIsoDate(String isoDate) {
    try {
      final date = _isoDateFormat.parse(isoDate);
      return _dateFormat.format(date);
    } catch (_) {
      return isoDate;
    }
  }

  /// Formata DateTime para DD/MM/YYYY HH:mm
  static String formatDateTime(DateTime dateTime) {
    return _dateTimeFormat.format(dateTime);
  }

  /// Formata TimeOfDay para HH:mm
  static String formatTimeOfDay(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// Converte string "HH:mm" para TimeOfDay
  static TimeOfDay? parseTimeString(String? timeStr) {
    if (timeStr == null || !timeStr.contains(':')) return null;
    final parts = timeStr.split(':');
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;
    return TimeOfDay(hour: hour, minute: minute);
  }

  /// Calcula a diferença em minutos entre dois horários "HH:mm".
  /// Suporta virada de meia-noite (ex: 22:00 às 02:00 -> 240 minutos).
  static int calculateMinutes(String startTime, String endTime) {
    final start = parseTimeString(startTime);
    final end = parseTimeString(endTime);
    if (start == null || end == null) return 0;

    final startMinutes = start.hour * 60 + start.minute;
    final endMinutes = end.hour * 60 + end.minute;

    if (endMinutes >= startMinutes) {
      return endMinutes - startMinutes;
    } else {
      // Passou da meia-noite
      return (24 * 60 - startMinutes) + endMinutes;
    }
  }

  /// Formata minutos em string legível: ex: 150 -> "2h 30min", 120 -> "2h", 45 -> "45min"
  static String formatMinutes(int minutes) {
    if (minutes <= 0) return '0min';
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;

    if (hours > 0 && remainingMinutes > 0) {
      return '${hours}h ${remainingMinutes}min';
    } else if (hours > 0) {
      return '${hours}h';
    } else {
      return '${remainingMinutes}min';
    }
  }

  /// Retorna o total de horas em formato decimal: ex: 90 min -> "1,5h"
  static String formatDecimalHours(int minutes) {
    final hours = minutes / 60.0;
    return '${hours.toStringAsFixed(1).replaceAll('.', ',')}h';
  }

  /// Verifica se a data é um Feriado Nacional Brasileiro oficial
  static String? getBrazilianHolidayName(DateTime date) {
    final m = date.month;
    final d = date.day;
    final y = date.year;

    // Feriados Nacionais Fixos
    if (m == 1 && d == 1) return 'Confraternização Universal';
    if (m == 4 && d == 21) return 'Tiradentes';
    if (m == 5 && d == 1) return 'Dia do Trabalhador';
    if (m == 9 && d == 7) return 'Independência do Brasil';
    if (m == 10 && d == 12) return 'N. Sra. Aparecida (Padroeira do Brasil)';
    if (m == 11 && d == 2) return 'Finados';
    if (m == 11 && d == 15) return 'Proclamação da República';
    if (m == 11 && d == 20) return 'Dia Nacional da Consciência Negra';
    if (m == 12 && d == 25) return 'Natal';

    // Feriados Móveis 2025 - 2028
    final movableHolidays = <String, String>{
      // 2025
      '2025-03-04': 'Carnaval',
      '2025-04-18': 'Sexta-feira Santa',
      '2025-06-19': 'Corpus Christi',
      // 2026
      '2026-02-17': 'Carnaval',
      '2026-04-03': 'Sexta-feira Santa',
      '2026-06-04': 'Corpus Christi',
      // 2027
      '2027-02-09': 'Carnaval',
      '2027-03-26': 'Sexta-feira Santa',
      '2027-05-27': 'Corpus Christi',
      // 2028
      '2028-02-29': 'Carnaval',
      '2028-04-14': 'Sexta-feira Santa',
      '2028-06-15': 'Corpus Christi',
    };

    final key = '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
    return movableHolidays[key];
  }

  /// Determina automaticamente o percentual e tipo de hora extra (50% ou 100%)
  /// baseado no dia (Domingo/Feriado = 100%, Dia Útil = 50%) e nas horas (noturno rural)
  static OvertimeRateCalculation calculateOvertimeRate({
    required DateTime date,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
    String? department,
  }) {
    final isSunday = date.weekday == DateTime.sunday;
    final holidayName = getBrazilianHolidayName(date);
    final isHoliday = holidayName != null;

    final is100Percent = isSunday || isHoliday;
    final percentage = is100Percent ? 100 : 50;
    final overtimeType = is100Percent ? '100% (Domingos/Feriados)' : '50% (Dia Útil)';

    // Verifica se atinge horário noturno rural (Lei 5.889/73):
    // Pecuária: das 20h às 04h | Outros setores: das 21h às 05h
    final isPecuaria = department?.toLowerCase().contains('pecuária') == true;
    final nightStartHour = isPecuaria ? 20 : 21;
    final nightEndHour = isPecuaria ? 4 : 5;

    bool hasNight = false;
    final startMin = startTime.hour * 60 + startTime.minute;
    final endMin = endTime.hour * 60 + endTime.minute;

    if (endMin >= startMin) {
      // Mesmo dia
      if (startTime.hour >= nightStartHour || endTime.hour >= nightStartHour || endTime.hour < nightEndHour) {
        hasNight = true;
      }
    } else {
      // Passou da meia-noite (madrugada) -> inevitavelmente pega horário noturno
      hasNight = true;
    }

    String explanation;
    if (isSunday) {
      explanation = 'Domingo (DSR/Descanso): Incide adicional de 100% conforme Art. 59 da CLT e Súmula 146 do TST.';
    } else if (isHoliday) {
      explanation = 'Feriado ($holidayName): Incide adicional de 100% conforme Lei 605/49.';
    } else {
      final weekDays = ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado'];
      final dayName = weekDays[date.weekday - 1];
      explanation = '$dayName (Dia Útil): Incide adicional padrão de 50% sobre a jornada extraordinária.';
    }

    return OvertimeRateCalculation(
      overtimeType: overtimeType,
      percentage: percentage,
      isSunday: isSunday,
      isHoliday: isHoliday,
      holidayName: holidayName,
      hasNightHours: hasNight,
      reasonExplanation: explanation,
    );
  }
}

class OvertimeRateCalculation {
  final String overtimeType;
  final int percentage;
  final bool isSunday;
  final bool isHoliday;
  final String? holidayName;
  final bool hasNightHours;
  final String reasonExplanation;

  OvertimeRateCalculation({
    required this.overtimeType,
    required this.percentage,
    required this.isSunday,
    required this.isHoliday,
    this.holidayName,
    required this.hasNightHours,
    required this.reasonExplanation,
  });

  String get rateLabel => '$percentage%';
}
