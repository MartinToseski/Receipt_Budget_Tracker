import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/spending_analysis_service.dart';

import '../../../../core/services/auth_service.dart';
import '../../../../core/widgets/user_profile_avatar.dart';
import '../../../categories/presentation/pages/categories_page.dart';
import '../../../expense_input/presentation/pages/expense_list_page.dart';
import '../../../expense_input/presentation/pages/scan_receipt_page.dart';
import '../../../challenges/presentation/pages/challenges_page.dart';

const _green = Color(0xFF08785C);
const _muted = Color(0xFF74817B);

const _colours = [
  _green,
  Color(0xFF536879),
  Color(0xFFF39A43),
  Color(0xFF4386D9),
  Color(0xFF9A5BE3),
];
String _money(double value) => '€${value.toStringAsFixed(2)}';
String _date(DateTime value) => '${value.day}/${value.month}/${value.year}';

const _service = SpendingAnalysisService();

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});
  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  int tab = 0;
  DateTime endDate = DateUtils.dateOnly(DateTime.now());
  DateTime get monthStart => DateTime(endDate.year, endDate.month);
  String? category;
  Future<List<Visualisation>>? savedCharts;
  Future<List<MonthlyReport>>? reportHistory;
  final deletingReports = <int>{};
  final deletedReportIds = <int>{};
  final reportDeleteErrors = <int, String>{};
  final deletingCharts = <int>{};
  bool generating = false;
  String? generationError;

  Future<void> edit([Visualisation? chart]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => VisualisationFormPage(initial: chart, endDate: endDate),
      ),
    );
    if (!mounted || saved != true) return;
    setState(() {
      savedCharts = null;
    });
  }

  Future<void> remove(Visualisation chart) async {
    final id = chart.id!;
    if (deletingCharts.contains(id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_outline, color: Colors.red),
        title: Text('Delete “${chart.name}”?'),
        content: const Text(
          'The chart will be removed from your dashboard. Your expense data stays untouched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => deletingCharts.add(id));
    try {
      await _service.deleteVisualisation(id);
      if (mounted) {
        setState(() {
          savedCharts = null;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorText(error, 'Unable to delete visualisation.')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => deletingCharts.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: const Text(
        'Insights',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      backgroundColor: Colors.transparent,
      actions: [
        IconButton(
          tooltip: 'Select analysis end date',
          icon: const Icon(Icons.calendar_today_outlined),
          onPressed: selectEndDate,
        ),
        const Padding(
          padding: EdgeInsets.only(right: 16),
          child: UserProfileAvatar(),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(fontSize: 12),
              ),
              segments: const [
                ButtonSegment(value: 0, label: Text('Dashboard')),
                ButtonSegment(value: 1, label: Text('Analysis')),
                ButtonSegment(value: 2, label: Text('Reports')),
              ],
              selected: {tab},
              onSelectionChanged: (value) => setState(() => tab = value.first),
            ),
            const SizedBox(height: 16),
            if (tab == 0) ...dashboard(),
            if (tab == 1) analysis(),
            if (tab == 2) ...reports(),
            const SizedBox(height: 16),
          ],
        ),
      ),
    ),
    bottomNavigationBar: SafeArea(
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children:
              [
                    TextButton(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ExpenseListPage(),
                        ),
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.receipt_long_outlined, color: _muted),
                          Text(
                            'Expenses',
                            style: TextStyle(fontSize: 10, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CategoriesPage(),
                        ),
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.sell_outlined, color: _muted),
                          Text(
                            'Categories',
                            style: TextStyle(fontSize: 10, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filled(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ScanReceiptPage(),
                        ),
                      ),
                      icon: const Icon(Icons.document_scanner_outlined),
                    ),
                    const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bar_chart, color: _green),
                        Text(
                          'Insights',
                          style: TextStyle(fontSize: 10, color: _green),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ChallengesPage(),
                        ),
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.emoji_events_outlined, color: _muted),
                          Text(
                            'Challenges',
                            style: TextStyle(fontSize: 10, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ]
                  .map(
                    (item) => Expanded(
                      child: FittedBox(fit: BoxFit.scaleDown, child: item),
                    ),
                  )
                  .toList(),
        ),
      ),
    ),
  );

  List<Widget> dashboard() => [
    _chartPanel(
      Visualisation(
        name: 'Spending by category',
        from: monthStart,
        to: endDate,
      ),
    ),
    _chartPanel(
      Visualisation(
        name: 'Daily spending',
        type: ChartType.bar,
        from: DateTime(endDate.year, endDate.month, endDate.day - 6),
        to: endDate,
      ),
      showEmptyDays: true,
    ),
    OutlinedButton.icon(
      onPressed: () => edit(),
      icon: const Icon(Icons.add),
      label: const Text('New visualisation'),
    ),
    _ApiResult(
      future: savedCharts ??= _service.visualisations(),
      errorMessage: 'Unable to load saved visualisations.',
      retry: () => setState(() {
        savedCharts = null;
      }),
      builder: (charts) => charts.isEmpty
          ? _panel(const Text('No saved visualisations yet.'))
          : Column(
              children: [
                for (final chart in charts)
                  KeyedSubtree(
                    key: ValueKey(chart.id),
                    child: _chartPanel(chart),
                  ),
              ],
            ),
    ),
  ];

  Widget _chartPanel(
    Visualisation chart, {
    bool showEmptyDays = false,
  }) => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => view(chart, showEmptyDays: showEmptyDays),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chart.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${chart.type.label} · ${_date(chart.from)} – ${_date(chart.to)}',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            if (deletingCharts.contains(chart.id))
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (chart.id != null)
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'View') view(chart);
                  if (value == 'Edit') edit(chart);
                  if (value == 'Delete') remove(chart);
                },
                itemBuilder: (_) => [
                  for (final action in ['View', 'Edit', 'Delete'])
                    PopupMenuItem(value: action, child: Text(action)),
                ],
              ),
          ],
        ),
        InkWell(
          onTap: () => view(chart, showEmptyDays: showEmptyDays),
          child: InsightChart(chart: chart, showEmptyDays: showEmptyDays),
        ),
      ],
    ),
  );

  Future<void> view(Visualisation chart, {bool showEmptyDays = false}) async {
    final result = await Navigator.push<(String, Visualisation)>(
      context,
      MaterialPageRoute(
        builder: (_) => VisualisationDetailsPage(
          chart: chart,
          showEmptyDays: showEmptyDays,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final (action, selectedChart) = result;
    if (action == 'edit') await edit(selectedChart);
    if (action == 'delete') await remove(selectedChart);
  }

  Future<void> selectEndDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: endDate,
      firstDate: DateTime(2000),
      lastDate: DateUtils.dateOnly(DateTime.now()),
    );
    if (!mounted || date == null) return;
    setState(() {
      endDate = date;
      generationError = null;
    });
  }

  Widget analysis() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextButton.icon(
        onPressed: selectEndDate,
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text('${_date(monthStart)} – ${_date(endDate)}'),
      ),
      _AnalysisData(
        from: monthStart,
        to: endDate,
        builder: (all) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (all.categories.isNotEmpty || category != null)
              DropdownButton<String>(
                value: category,
                hint: const Text('All categories'),
                isExpanded: true,
                items: [
                  const DropdownMenuItem(child: Text('All categories')),
                  for (final name in {
                    ...all.categories.map((row) => row.name),
                    ?category,
                  })
                    DropdownMenuItem(
                      value: name,
                      child: Text(name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => category = value),
              ),
            if (category == null)
              _analysisSummary(all)
            else
              _AnalysisData(
                from: monthStart,
                to: endDate,
                categories: {category!},
                builder: _analysisSummary,
              ),
          ],
        ),
      ),
    ],
  );

  Future<void> generateReport() async {
    final period = monthStart;
    setState(() {
      generating = true;
      generationError = null;
    });
    try {
      await _service.generateReport(period);
      if (mounted) {
        setState(() {
          reportHistory = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              generationError = _errorText(error, 'Unable to generate report.'),
        );
      }
    } finally {
      if (mounted) setState(() => generating = false);
    }
  }

  Future<void> confirmReportDeletion(MonthlyReport report) async {
    final month = MaterialLocalizations.of(context)
        .formatMonthYear(report.month);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this report?'),
        content: Text(
          'This will remove the saved $month report. Your expenses will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) await deleteReport(report.id);
  }

  Future<void> deleteReport(int id) async {
    if (deletingReports.contains(id)) return;
    setState(() {
      deletingReports.add(id);
      reportDeleteErrors.remove(id);
    });
    try {
      await _service.deleteReport(id);
      if (mounted) setState(() => deletedReportIds.add(id));
    } catch (error) {
      if (mounted) {
        setState(() {
          reportDeleteErrors[id] = _errorText(
            error,
            'Unable to delete report.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => deletingReports.remove(id));
    }
  }

  List<Widget> reports() => [
    _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            onPressed: generating ? null : selectEndDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(
              MaterialLocalizations.of(context).formatMonthYear(endDate),
            ),
          ),
          FilledButton(
            onPressed: generating ? null : generateReport,
            child: const Text('Generate report'),
          ),
          if (generating) const _Loading(),
          if (generationError != null)
            _ApiError(message: generationError!, retry: generateReport),
        ],
      ),
    ),
    const Text('Past reports', style: TextStyle(color: _muted)),
    const SizedBox(height: 12),
    _ApiResult(
      future: reportHistory ??= _service.reports(),
      errorMessage: 'Unable to load report history.',
      retry: () => setState(() {
        reportHistory = null;
      }),
      builder: (reports) {
        final remaining = reports
            .where((report) => !deletedReportIds.contains(report.id))
            .toList();
        return remaining.isEmpty
            ? _panel(const Text('No monthly reports yet.'))
            : Column(
                children: [for (final report in remaining) _reportCard(report)],
              );
      },
    ),
    const SizedBox(height: 16),
    const _MonthlyReportEmailSettings(),
  ];

  Widget _reportCard(MonthlyReport report) {
    final month = MaterialLocalizations.of(context)
        .formatMonthYear(report.month);
    final error = reportDeleteErrors[report.id];
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(month),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Total spending: ${_money(report.analysis.total)}'),
                Text('Expenses: ${report.analysis.expenseCount}'),
                Text('Average expense: ${_money(report.analysis.average)}'),
                if (report.analysis.topCategory.isNotEmpty)
                  Text('Top category: ${report.analysis.topCategory}'),
                Text('Trend: ${_trendText(report.analysis)}'),
                Text('Generated: ${_generatedAt(context, report.generatedAt)}'),
              ],
            ),
            trailing: deletingReports.contains(report.id)
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : PopupMenuButton<String>(
                    tooltip: 'Options for $month report',
                    onSelected: (_) => confirmReportDeletion(report),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
            onTap: deletingReports.contains(report.id)
                ? null
                : () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _ReportDetailsPage(report: report),
                    ),
                  ),
          ),
          if (error != null)
            _ApiError(message: error, retry: () => deleteReport(report.id)),
        ],
      ),
    );
  }
}

class _MonthlyReportEmailSettings extends StatefulWidget {
  const _MonthlyReportEmailSettings();

  @override
  State<_MonthlyReportEmailSettings> createState() =>
      _MonthlyReportEmailSettingsState();
}

class _MonthlyReportEmailSettingsState
    extends State<_MonthlyReportEmailSettings> {
  late Future<MonthlyReportEmailSchedule> _schedule = _service
      .reportEmailSchedule();
  MonthlyReportEmailSchedule? _current;
  bool _enabled = false;
  int _day = 1;
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  bool _saving = false;
  String? _error;

  void _apply(MonthlyReportEmailSchedule schedule) {
    if (_current != null) return;
    _current = schedule;
    _enabled = schedule.enabled;
    _day = schedule.dayOfMonth;
    _time = TimeOfDay(
      hour: schedule.sendTime.hour,
      minute: schedule.sendTime.minute,
    );
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await _service.saveReportEmailSchedule(
        MonthlyReportEmailSchedule(
          enabled: _enabled,
          dayOfMonth: _day,
          sendTime: TimeOfDayValue(_time.hour, _time.minute),
          timezone: _current?.timezone ?? 'Europe/Vilnius',
          verifiedEmail: _current?.verifiedEmail ?? '',
          lastSentAt: _current?.lastSentAt,
        ),
      );
      if (mounted) {
        setState(() {
          _current = saved;
          _saving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Monthly report email settings saved.')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _errorText(error, 'Unable to save report email settings.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _panel(
    FutureBuilder<MonthlyReportEmailSchedule>(
      future: _schedule,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        if (snapshot.hasError) {
          return _ApiError(
            message: _errorText(
              snapshot.error,
              'Unable to load report email settings.',
            ),
            retry: () => setState(() {
              _current = null;
              _schedule = _service.reportEmailSchedule();
            }),
          );
        }
        final schedule = snapshot.requireData;
        _apply(schedule);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Monthly report email',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              schedule.verifiedEmail.isEmpty
                  ? 'Verify your email to receive automatic reports.'
                  : 'Reports will be sent to: ${schedule.verifiedEmail}',
            ),
            const SizedBox(height: 4),
            const Text(
              'Schedule times use Lithuania local time (Europe/Vilnius), including daylight saving time.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Send automatically'),
              value: _enabled,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _enabled = value),
            ),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _day,
                    decoration: const InputDecoration(
                      labelText: 'Day of month',
                    ),
                    items: [
                      for (var day = 1; day <= 31; day++)
                        DropdownMenuItem(value: day, child: Text('$day')),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) {
                            if (value != null) setState(() => _day = value);
                          },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Time of day'),
                    subtitle: Text(_time.format(context)),
                    onTap: _saving
                        ? null
                        : () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: _time,
                            );
                            if (picked != null && mounted) {
                              setState(() => _time = picked);
                            }
                          },
                  ),
                ),
              ],
            ),
            const Text(
              'If a month has fewer days, day 31 uses that month\'s last day. Reports cover the previous completed month.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
            ],
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        );
      },
    ),
  );
}

String _generatedAt(BuildContext context, DateTime date) =>
    '${MaterialLocalizations.of(context).formatMediumDate(date)} '
    '${TimeOfDay.fromDateTime(date).format(context)}';

String _trendText(SpendingAnalysis data) {
  final trend = switch (data.direction) {
    'increasing' => 'Increased',
    'decreasing' => 'Decreased',
    _ => 'Unchanged',
  };
  final change = data.percentageChange;
  return change == null
      ? '$trend – no previous spending baseline'
      : '$trend · ${change.abs().toStringAsFixed(1)}%';
}

class _ReportDetailsPage extends StatefulWidget {
  const _ReportDetailsPage({required this.report});
  final MonthlyReport report;

  @override
  State<_ReportDetailsPage> createState() => _ReportDetailsPageState();
}

class _ReportDetailsPageState extends State<_ReportDetailsPage> {
  late Future<MonthlyReport> report = _service.report(widget.report.id);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        MaterialLocalizations.of(context).formatMonthYear(widget.report.month),
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ApiResult(
              future: report,
              errorMessage: 'Unable to load report.',
              retry: () => setState(() {
                report = _service.report(widget.report.id);
              }),
              builder: (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Generated: ${_generatedAt(context, data.generatedAt)}'),
                  const SizedBox(height: 12),
                  _analysisSummary(data.analysis),
                  if (data.analysis.categories.isNotEmpty)
                    _panel(
                      Column(
                        children: [
                          for (final category in data.analysis.categories)
                            ListTile(
                              title: Text(category.name),
                              trailing: Text(_money(category.total)),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _analysisSummary(SpendingAnalysis data) {
  return _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Daily average', style: TextStyle(color: _muted)),
        if (data.expenseCount == 0) const Text(_emptyAnalysis),
        Text(
          _money(data.dailyAverage),
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),
        Text(
          _trendText(data),
          style: TextStyle(
            color: data.direction == 'increasing' ? Colors.red : _green,
          ),
        ),
        Text(
          'Previous period \u00b7 ${_date(data.previousFrom)} \u2013 ${_date(data.previousTo)} \u00b7 ${_money(data.previousTotal)}',
        ),
        const Divider(),
        if (data.topCategory.isNotEmpty)
          Text('Biggest category: ${data.topCategory}'),
        Text('Total spending: ${_money(data.total)}'),
        Text('Expenses: ${data.expenseCount}'),
        if (data.expenseCount > 0) ...[
          Text('Average expense: ${_money(data.average)}'),
          Text('Smallest expense: ${_money(data.minimum)}'),
          Text('Largest expense: ${_money(data.maximum)}'),
        ],
      ],
    ),
  );
}

Widget _panel(Widget child) => Container(
  margin: const EdgeInsets.only(bottom: 14),
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: const Color(0xFFE2E8E4)),
  ),
  child: Material(color: Colors.transparent, child: child),
);

class VisualisationDetailsPage extends StatefulWidget {
  const VisualisationDetailsPage({
    super.key,
    required this.chart,
    this.showEmptyDays = false,
  });
  final bool showEmptyDays;
  final Visualisation chart;

  @override
  State<VisualisationDetailsPage> createState() =>
      _VisualisationDetailsPageState();
}

class _VisualisationDetailsPageState extends State<VisualisationDetailsPage> {
  late Future<Visualisation> chart = _service.visualisation(widget.chart.id!);

  @override
  Widget build(BuildContext context) {
    if (widget.chart.id == null) return _details(widget.chart);
    return _ApiResult(
      future: chart,
      errorMessage: 'Unable to load visualisation.',
      retry: () => setState(() {
        chart = _service.visualisation(widget.chart.id!);
      }),
      builder: _details,
      placeholder: (child) => Scaffold(
        appBar: AppBar(title: Text(widget.chart.name)),
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }

  Widget _details(Visualisation chart) => Scaffold(
    appBar: AppBar(
      title: Text(chart.name),
      actions: [
        if (chart.id != null) ...[
          IconButton(
            tooltip: 'Edit visualisation',
            onPressed: () => Navigator.pop(context, ('edit', chart)),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Delete visualisation',
            onPressed: () => Navigator.pop(context, ('delete', chart)),
            icon: const Icon(Icons.delete_outline, color: Colors.red),
          ),
        ],
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('${_date(chart.from)} – ${_date(chart.to)}'),
            Text(
              chart.categories.isEmpty
                  ? 'All categories'
                  : chart.categories.join(', '),
            ),
            const SizedBox(height: 16),
            _panel(
              InsightChart(
                chart: chart,
                showTotals: true,
                showEmptyDays: widget.showEmptyDays,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class VisualisationFormPage extends StatefulWidget {
  const VisualisationFormPage({super.key, this.initial, this.endDate});
  final DateTime? endDate;
  final Visualisation? initial;
  @override
  State<VisualisationFormPage> createState() => _VisualisationFormPageState();
}

class _VisualisationFormPageState extends State<VisualisationFormPage> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text: widget.initial?.name ?? 'Spending by category',
  );
  late ChartType type = widget.initial?.type ?? ChartType.donut;
  late final defaultEnd = widget.endDate ?? DateUtils.dateOnly(DateTime.now());
  late DateTime from =
      widget.initial?.from ?? DateTime(defaultEnd.year, defaultEnd.month);
  late DateTime to = widget.initial?.to ?? defaultEnd;
  bool saving = false;
  String? saveError;
  late Set<String> categories = {...?widget.initial?.categories};
  String range = 'Custom';
  bool invalidDate = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> pick(bool start) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial = start ? from : to;
    final value = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(today) ? today : initial,
      firstDate: DateTime(1),
      lastDate: today,
    );
    if (value != null && mounted) {
      setState(() {
        if (start) {
          from = value;
        } else {
          to = value;
        }
        range = 'Custom';
        invalidDate = to.isBefore(from);
      });
    }
  }

  Future<void> save() async {
    final validName = form.currentState!.validate();
    setState(() => invalidDate = to.isBefore(from));
    if (!validName || invalidDate) return;
    setState(() {
      saving = true;
      saveError = null;
    });
    try {
      await _service.saveVisualisation(
        Visualisation(
          id: widget.initial?.id,
          name: name.text.trim(),
          type: type,
          from: from,
          to: to,
          categories: {...categories},
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          saving = false;
          saveError = _errorText(error, 'Unable to save visualisation.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? 'New visualisation' : 'Edit visualisation',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Name'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: name,
                  maxLength: 100,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 24),
                const Text('Chart type'),
                const SizedBox(height: 8),
                SegmentedButton<ChartType>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: ChartType.donut,
                      icon: Icon(Icons.pie_chart_outline),
                      label: Text('Donut'),
                    ),
                    ButtonSegment(
                      value: ChartType.bar,
                      icon: Icon(Icons.bar_chart),
                      label: Text('Bars'),
                    ),
                    ButtonSegment(
                      value: ChartType.line,
                      icon: Icon(Icons.show_chart),
                      label: Text('Line'),
                    ),
                  ],
                  selected: {type},
                  onSelectionChanged: (value) =>
                      setState(() => type = value.first),
                ),
                const SizedBox(height: 24),
                const Text('Date range'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final label in [
                      'This month',
                      '3 months',
                      '6 months',
                      'Custom',
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: range == label,
                        onSelected: (_) {
                          if (label == 'Custom') {
                            setState(() => range = label);
                            return;
                          }
                          final now = defaultEnd;
                          setState(() {
                            range = label;
                            from = DateTime(
                              now.year,
                              now.month -
                                  (label == '6 months'
                                      ? 5
                                      : label == '3 months'
                                      ? 2
                                      : 0),
                            );
                            to = now;
                            invalidDate = false;
                          });
                        },
                      ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('From'),
                        subtitle: Text(_date(from)),
                        onTap: () => pick(true),
                      ),
                    ),
                    Expanded(
                      child: ListTile(
                        title: const Text('To'),
                        subtitle: Text(_date(to)),
                        onTap: () => pick(false),
                      ),
                    ),
                  ],
                ),
                if (invalidDate)
                  const Text(
                    'End date must be after or equal to start date',
                    style: TextStyle(color: Colors.red),
                  ),
                const SizedBox(height: 16),
                const Text('Categories'),
                if (!invalidDate)
                  _AnalysisData(
                    from: from,
                    to: to,
                    builder: (data) => Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: categories.isEmpty,
                          onSelected: (_) => setState(() => categories.clear()),
                        ),
                        for (final c in {
                          ...categories,
                          ...data.categories.map((row) => row.name),
                        })
                          FilterChip(
                            label: Text(c),
                            selected: categories.contains(c),
                            onSelected: (selected) => setState(() {
                              if (selected) {
                                categories.add(c);
                              } else {
                                categories.remove(c);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 48),
                if (saveError != null)
                  Text(saveError!, style: const TextStyle(color: Colors.red)),
                if (saving) const _Loading(),
                FilledButton(
                  onPressed: saving ? null : save,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      widget.initial == null
                          ? 'Create & add to dashboard'
                          : 'Save changes',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

const _emptyAnalysis = 'No expenses in this period.';

class _AnalysisData extends StatefulWidget {
  const _AnalysisData({
    required this.from,
    required this.to,
    this.categories = const {},
    required this.builder,
  });

  final DateTime from, to;
  final Set<String> categories;
  final Widget Function(SpendingAnalysis) builder;

  @override
  State<_AnalysisData> createState() => _AnalysisDataState();
}

class _AnalysisDataState extends State<_AnalysisData> {
  late Future<SpendingAnalysis> _result = _fetch();

  Future<SpendingAnalysis> _fetch() => const SpendingAnalysisService().fetch(
    widget.from,
    widget.to,
    categories: widget.categories,
  );

  @override
  void didUpdateWidget(covariant _AnalysisData oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.from != oldWidget.from ||
        widget.to != oldWidget.to ||
        !setEquals(widget.categories, oldWidget.categories)) {
      _result = _fetch();
    }
  }

  @override
  Widget build(BuildContext context) => _ApiResult(
    future: _result,
    errorMessage: 'Unable to load spending analysis.',
    retry: () => setState(() {
      _result = _fetch();
    }),
    builder: widget.builder,
  );
}

String _errorText(Object? error, String fallback) =>
    error is AuthException ? error.toString() : fallback;

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(16),
    child: Center(child: CircularProgressIndicator(semanticsLabel: 'Loading')),
  );
}

class _ApiError extends StatelessWidget {
  const _ApiError({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(message),
      TextButton(onPressed: retry, child: const Text('Retry')),
    ],
  );
}

class _ApiResult<T> extends StatelessWidget {
  const _ApiResult({
    required this.future,
    required this.errorMessage,
    required this.retry,
    required this.builder,
    this.placeholder,
  });
  final Widget Function(Widget)? placeholder;
  final Future<T> future;
  final String errorMessage;
  final VoidCallback retry;
  final Widget Function(T) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return _placeholder(const _Loading());
      }
      if (snapshot.hasError) {
        return _placeholder(
          _ApiError(
            message: _errorText(snapshot.error, errorMessage),
            retry: retry,
          ),
        );
      }
      return builder(snapshot.requireData);
    },
  );

  Widget _placeholder(Widget child) => placeholder?.call(child) ?? child;
}

class InsightChart extends StatelessWidget {
  const InsightChart({
    super.key,
    required this.chart,
    this.showTotals = false,
    this.showEmptyDays = false,
  });
  final bool showEmptyDays;

  final Visualisation chart;
  final bool showTotals;

  @override
  Widget build(BuildContext context) => _AnalysisData(
    from: chart.from,
    to: chart.to,
    categories: chart.categories,
    builder: (data) {
      if (data.expenseCount == 0 && !showEmptyDays) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Text(_emptyAnalysis),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (data.expenseCount == 0) const Text(_emptyAnalysis),
          if (showTotals) ...[
            const Text('Total spending', style: TextStyle(color: _muted)),
            Text(
              _money(data.total),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: chart.type == ChartType.donut ? _donut(data) : _daily(data),
          ),
        ],
      );
    },
  );

  Widget _donut(SpendingAnalysis data) {
    final values = data.categories.map((row) => row.total.abs()).toList();
    final total = values.fold<double>(0, (sum, value) => sum + value);
    final hasNegative = data.categories.any((row) => row.total < 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (total > 0) ...[
              Expanded(
                child: SizedBox(
                  height: 145,
                  child: CustomPaint(
                    painter: _ChartPainter(type: chart.type, values: values),
                  ),
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                children: [
                  for (var i = 0; i < data.categories.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Icon(Icons.circle, size: 8, color: _chartColour(i)),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              data.categories[i].name,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            total == 0 || hasNegative
                                ? _money(data.categories[i].total)
                                : '${(100 * values[i] / total).toStringAsFixed(0)}%',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (hasNegative)
          const Text('Slices show the size of each category’s net total.'),
        if (total == 0) const Text('Category totals are zero.'),
      ],
    );
  }

  Widget _daily(SpendingAnalysis data) {
    final from = DateTime.utc(
      chart.from.year,
      chart.from.month,
      chart.from.day,
    );
    final to = DateTime.utc(chart.to.year, chart.to.month, chart.to.day);
    final days = to.difference(from).inDays + 1;
    final values = List.generate(days, (i) {
      final day = from.add(Duration(days: i));
      return data.daily[DateTime(day.year, day.month, day.day)] ?? 0.0;
    });
    final labelCount = math.min(days, 7);
    return Column(
      children: [
        SizedBox(
          height: 180,
          width: double.infinity,
          child: CustomPaint(
            painter: _ChartPainter(type: chart.type, values: values),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (int i = 0; i < labelCount; i++)
              Expanded(
                child: Builder(
                  builder: (context) {
                    final offset = labelCount == 1
                        ? 0
                        : (i * (days - 1) / (labelCount - 1)).round();
                    final day = from.add(Duration(days: offset));
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${day.day}/${day.month}',
                        style: const TextStyle(color: _muted, fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
        if (showTotals)
          for (var i = 0; i < days; i++)
            if (showEmptyDays ||
                data.daily.containsKey(
                  DateTime(from.year, from.month, from.day + i),
                ))
              ListTile(
                title: Text(
                  _date(DateTime(from.year, from.month, from.day + i)),
                ),
                trailing: Text(_money(values[i])),
              ),
      ],
    );
  }
}

Color _chartColour(int index) => _colours[index % _colours.length];

class _ChartPainter extends CustomPainter {
  _ChartPainter({required this.type, required this.values});
  final ChartType type;
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = true;
    if (type == ChartType.donut) {
      final rect = Rect.fromCircle(
        center: size.center(Offset.zero),
        radius: math.min(size.width, size.height) * .38,
      );
      final total = values.fold<double>(0, (sum, value) => sum + value);
      double start = -math.pi / 2;
      for (var i = 0; i < values.length; i++) {
        final sweep = values[i] / total * math.pi * 2;
        final gap = math.min(.05, sweep / 4);
        paint
          ..color = _chartColour(i)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22;
        canvas.drawArc(rect, start + gap / 2, sweep - gap, false, paint);
        start += sweep;
      }
      return;
    }

    paint
      ..color = const Color(0xFFE2E8E4)
      ..strokeWidth = 1;
    for (int i = 1; i <= 4; i++) {
      final y = size.height * i / 5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    final high = values.fold<double>(0, math.max);
    final low = values.fold<double>(0, math.min);
    final range = high - low;
    final width = size.width / values.length;
    double y(double value) => range == 0
        ? size.height - 6
        : 6 + (high - value) / range * (size.height - 12);
    final baseline = y(0);
    canvas.drawLine(Offset(0, baseline), Offset(size.width, baseline), paint);
    if (type == ChartType.bar) {
      for (var i = 0; i < values.length; i++) {
        final end = y(values[i]);
        paint.color = values[i] == high ? _green : const Color(0xFFC2DDD3);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              width * (i + .2),
              math.min(baseline, end),
              width * (i + .8),
              math.max(baseline, end),
            ),
            const Radius.circular(5),
          ),
          paint,
        );
      }
      return;
    }

    final path = Path()..moveTo(width / 2, y(values.first));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(width * (i + .5), y(values[i]));
    }
    final area = Path.from(path)
      ..lineTo(size.width - width / 2, baseline)
      ..lineTo(width / 2, baseline)
      ..close();
    canvas.drawPath(area, paint..color = _green.withValues(alpha: .10));
    paint
      ..color = _green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawPath(path, paint);
    if (values.length == 1) {
      canvas.drawCircle(Offset(width / 2, y(values.first)), 3, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) =>
      type != oldDelegate.type || !listEquals(values, oldDelegate.values);
}
