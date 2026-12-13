import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/services/auth_service.dart';

class SpendingAnalysis {
  SpendingAnalysis.fromJson(Map<String, dynamic> json)
    : expenseCount = json['expense_count'] as int,
      total = _number(json['total_spending']),
      average = _number(json['average_spending']),
      dailyAverage = _number(json['daily_average']),
      minimum = _number(json['min_spending']),
      maximum = _number(json['max_spending']),
      topCategory = json['top_category'] as String,
      categories = [
        for (final row in json['category_totals'] as List)
          (name: row['category'] as String, total: _number(row['total'])),
      ],
      daily = {
        for (final row in json['daily_totals'] as List)
          DateTime.parse(row['date'] as String): _number(row['total']),
      },
      previousTotal = _number(json['trend']['previous_total']),
      previousFrom = DateTime.parse(
        json['trend']['previous_period']['date_from'] as String,
      ),
      previousTo = DateTime.parse(
        json['trend']['previous_period']['date_to'] as String,
      ),
      direction = json['trend']['direction'] as String,
      percentageChange = (json['trend']['percentage_change'] as num?)
          ?.toDouble();

  final int expenseCount;
  final double total, average, dailyAverage, minimum, maximum, previousTotal;
  final DateTime previousFrom, previousTo;
  final String topCategory, direction;
  final double? percentageChange;
  final List<({String name, double total})> categories;
  final Map<DateTime, double> daily;

  static double _number(Object? value) => double.parse(value.toString());
}

String _apiDate(DateTime date) => date.toIso8601String().split('T').first;

enum ChartType {
  donut('Donut'),
  bar('Bars'),
  line('Line');

  const ChartType(this.label);
  final String label;
}

class Visualisation {
  Visualisation({
    this.id,
    required this.name,
    this.type = ChartType.donut,
    required this.from,
    required this.to,
    this.categories = const {},
  });

  factory Visualisation.fromJson(Map<String, dynamic> json) => Visualisation(
    id: json['id'] as int,
    name: json['name'] as String,
    type: ChartType.values.byName(json['chart_type'] as String),
    from: DateTime.parse(json['date_from'] as String),
    to: DateTime.parse(json['date_to'] as String),
    categories: Set<String>.from(json['categories'] as List),
  );

  final int? id;
  final String name;
  final ChartType type;
  final DateTime from, to;
  final Set<String> categories;

  Map<String, Object> toJson() => {
    'name': name,
    'chart_type': type.name,
    'date_from': _apiDate(from),
    'date_to': _apiDate(to),
    'categories': categories.toList(),
  };
}

class MonthlyReport {
  MonthlyReport.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      month = DateTime(json['year'] as int, json['month'] as int),
      generatedAt = DateTime.parse(json['generated_at'] as String).toLocal(),
      analysis = SpendingAnalysis.fromJson(json);

  final int id;
  final DateTime month, generatedAt;
  final SpendingAnalysis analysis;
}

class MonthlyReportEmailSchedule {
  MonthlyReportEmailSchedule({
    required this.enabled,
    required this.dayOfMonth,
    required this.sendTime,
    required this.timezone,
    required this.verifiedEmail,
    this.lastSentAt,
  });

  MonthlyReportEmailSchedule.fromJson(Map<String, dynamic> json)
    : enabled = json['enabled'] as bool? ?? false,
      dayOfMonth = json['day_of_month'] as int? ?? 1,
      sendTime = _parseTime(json['send_time']?.toString() ?? '09:00:00'),
      timezone = json['timezone']?.toString() ?? 'Europe/Vilnius',
      verifiedEmail = json['verified_email']?.toString() ?? '',
      lastSentAt = json['last_sent_at'] == null
          ? null
          : DateTime.parse(json['last_sent_at'] as String).toLocal();

  final bool enabled;
  final int dayOfMonth;
  final TimeOfDayValue sendTime;
  final String timezone, verifiedEmail;
  final DateTime? lastSentAt;

  Map<String, Object> toJson() => {
    'enabled': enabled,
    'day_of_month': dayOfMonth,
    'send_time':
        '${sendTime.hour.toString().padLeft(2, '0')}:${sendTime.minute.toString().padLeft(2, '0')}:00',
  };

  static TimeOfDayValue _parseTime(String value) {
    final parts = value.split(':');
    return TimeOfDayValue(
      int.tryParse(parts.first) ?? 9,
      int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
  }
}

class TimeOfDayValue {
  const TimeOfDayValue(this.hour, this.minute);
  final int hour, minute;
}

class SpendingAnalysisService {
  const SpendingAnalysisService();

  Future<SpendingAnalysis> fetch(
    DateTime from,
    DateTime to, {
    Set<String> categories = const {},
  }) async => SpendingAnalysis.fromJson(
    await _request(
      'spending-analysis/',
      query: {
        'date_from': _apiDate(from),
        'date_to': _apiDate(to),
        if (categories.isNotEmpty) 'category': categories.toList(),
      },
    ) as Map<String, dynamic>,
  );

  Future<List<Visualisation>> visualisations() async => [
    for (final row in await _request('visualisations/') as List)
      Visualisation.fromJson(row as Map<String, dynamic>),
  ];

  Future<Visualisation> visualisation(int id) async => Visualisation.fromJson(
    await _request('visualisations/$id/') as Map<String, dynamic>,
  );

  Future<void> saveVisualisation(Visualisation chart) async {
    final id = chart.id;
    await _request(
      id == null ? 'visualisations/' : 'visualisations/$id/',
      method: id == null ? 'POST' : 'PUT',
      body: chart.toJson(),
    );
  }

  Future<void> deleteVisualisation(int id) async {
    await _request('visualisations/$id/', method: 'DELETE');
  }

  Future<List<MonthlyReport>> reports() async => [
    for (final row in await _request('monthly-reports/') as List)
      MonthlyReport.fromJson(row as Map<String, dynamic>),
  ];

  Future<MonthlyReport> report(int id) async => MonthlyReport.fromJson(
    await _request('monthly-reports/$id/') as Map<String, dynamic>,
  );

  Future<void> deleteReport(int id) async {
    await _request('monthly-reports/$id/', method: 'DELETE');
  }

  Future<MonthlyReport> generateReport(DateTime month) async =>
      MonthlyReport.fromJson(
        await _request(
          'monthly-reports/',
          method: 'POST',
          body: {'month': month.month, 'year': month.year},
        ) as Map<String, dynamic>,
      );

  Future<MonthlyReportEmailSchedule> reportEmailSchedule() async =>
      MonthlyReportEmailSchedule.fromJson(
        await _request('report-email-schedule/') as Map<String, dynamic>,
      );

  Future<MonthlyReportEmailSchedule> saveReportEmailSchedule(
    MonthlyReportEmailSchedule schedule,
  ) async => MonthlyReportEmailSchedule.fromJson(
    await _request(
      'report-email-schedule/',
      method: 'PUT',
      body: schedule.toJson(),
    ) as Map<String, dynamic>,
  );

  Future<Object?> _request(
    String path, {
    String method = 'GET',
    Map<String, Object>? query,
    Map<String, Object>? body,
  }) async {
    final token = await const AuthService().getToken();
    if (token == null || token.isEmpty) {
      throw AuthException('Your session has expired. Please sign in again.');
    }

    final uri = Uri.parse('${AuthService.baseUrl}/api/$path')
        .replace(queryParameters: query);
    final request = http.Request(method, uri)
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Token $token',
      });
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final client = http.Client();
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 401) {
        throw AuthException('Your session has expired. Please sign in again.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Insights request failed (${response.statusCode}).');
      }
      return response.bodyBytes.isEmpty
          ? null
          : jsonDecode(utf8.decode(response.bodyBytes));
    } finally {
      client.close();
    }
  }
}
