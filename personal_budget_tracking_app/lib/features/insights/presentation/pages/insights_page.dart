import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/widgets/user_profile_avatar.dart';
import '../../../categories/presentation/pages/categories_page.dart';
import '../../../expense_input/presentation/pages/expense_list_page.dart';
import '../../../expense_input/presentation/pages/scan_receipt_page.dart';
import '../../../challenges/presentation/pages/challenges_page.dart';

const _green = Color(0xFF08785C);
const _muted = Color(0xFF74817B);
const _mint = Color(0xFFDDF2EA);
const _categories = [
  'Groceries',
  'Housing',
  'Eating out',
  'Transport',
  'Other',
];
const _colours = [
  _green,
  Color(0xFF536879),
  Color(0xFFF39A43),
  Color(0xFF4386D9),
  Color(0xFF9A5BE3),
];
const _months = ['June', 'July', 'August', 'September', 'October', 'November'];
const _totals = [510.40, 610.45, 498.00, 575.30, 552.10, 486.20];
String _money(double value) => '€${value.toStringAsFixed(2)}';
String _date(DateTime value) => '${value.day}/${value.month}/${value.year}';

class Visualisation {
  Visualisation({
    required this.name,
    this.type = 'Donut',
    required this.from,
    required this.to,
    Set<String>? categories,
  }) : categories = categories ?? <String>{};
  final String name, type;
  final DateTime from, to;
  final Set<String> categories;
}

// Shared for the lifetime of the app, including when navigating back to Expenses.
class _InsightsStore {
  static final charts = <Visualisation>[
    Visualisation(
      name: 'Spending by category',
      from: DateTime(2026, 11),
      to: DateTime(2026, 11, 30),
    ),
    Visualisation(
      name: 'Daily spending',
      type: 'Bars',
      from: DateTime(2026, 11, 24),
      to: DateTime(2026, 11, 30),
    ),
  ];
  static bool emailReports = true;
}

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});
  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  int tab = 0;
  int month = 5;
  String category = 'All categories';

  Future<void> edit([Visualisation? chart]) async {
    final result = await Navigator.push<Visualisation>(
      context,
      MaterialPageRoute(builder: (_) => VisualisationFormPage(initial: chart)),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (chart == null) {
        _InsightsStore.charts.add(result);
      } else {
        final index = _InsightsStore.charts.indexOf(chart);
        if (index >= 0) _InsightsStore.charts[index] = result;
      }
    });
  }

  Future<void> remove(Visualisation chart) async {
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
    if (mounted && confirmed == true) {
      setState(() => _InsightsStore.charts.remove(chart));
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
          tooltip: 'Select analysis month',
          icon: const Icon(Icons.calendar_today_outlined),
          onPressed: () async {
            final date = await showDatePicker(
              context: context,
              initialDate: DateTime(2026, month + 6, 1),
              firstDate: DateTime(2026, 6),
              lastDate: DateTime(2026, 11, 30),
            );
            if (date != null && mounted) {
              setState(() {
                month = date.month - 6;
                tab = 1;
              });
            }
          },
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
            if (tab == 0) ...[
              for (final chart in _InsightsStore.charts)
                _panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => view(chart),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    chart.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${chart.type} · ${_date(chart.from)} – ${_date(chart.to)}',
                                    style: const TextStyle(
                                      color: _muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'View') view(chart);
                              if (value == 'Edit') edit(chart);
                              if (value == 'Delete') remove(chart);
                            },
                            itemBuilder: (_) => ['View', 'Edit', 'Delete']
                                .map(
                                  (value) => PopupMenuItem(
                                    value: value,
                                    child: Text(value),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: () => view(chart),
                        child: InsightChart(chart: chart),
                      ),
                    ],
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => edit(),
                icon: const Icon(Icons.add),
                label: const Text('New visualisation'),
              ),
              if (_InsightsStore.charts.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Create a visualisation to start your dashboard.',
                  ),
                ),
            ],
            if (tab == 1) ...analysis(),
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

  Future<void> view(Visualisation chart) async {
    final action = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => VisualisationDetailsPage(chart: chart)),
    );
    if (!mounted) return;
    if (action == 'edit') await edit(chart);
    if (action == 'delete') await remove(chart);
  }

  List<Widget> analysis() {
    final factor = category == 'All categories'
        ? 1.0
        : [0.38, 0.25, 0.15, 0.10, 0.12][_categories.indexOf(category)];
    final total = _totals[month] * factor;
    final previous = _totals[month == 0 ? 0 : month - 1] * factor;
    final change = (total - previous) / previous * 100;
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          DropdownButton<int>(
            value: month,
            items: List.generate(
              6,
              (i) => DropdownMenuItem(value: i, child: Text(_months[i])),
            ),
            onChanged: (value) => setState(() => month = value!),
          ),
          DropdownButton<String>(
            value: category,
            items: [
              'All categories',
              ..._categories,
            ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
            onChanged: (value) => setState(() => category = value!),
          ),
        ],
      ),
      _panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Daily average', style: TextStyle(color: _muted)),
            Text(
              _money(total / DateTime(2026, month + 7, 0).day),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            Text(
              month == 0
                  ? 'Monthly overview'
                  : '${change.toStringAsFixed(1)}% vs ${_months[month - 1]}',
              style: TextStyle(color: change > 0 ? Colors.red : _green),
            ),
            const Divider(),
            Text(
              'Biggest category: ${category == 'All categories' ? 'Groceries' : category}',
            ),
            Text('Total spending: ${_money(total)}'),
          ],
        ),
      ),
      _panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Most bought',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            for (final item
                in [
                  ('Coffee to go', 11),
                  ('Milk', 7),
                  ('Bolt rides', 6),
                  ('Bread', 4),
                ].where(
                  (item) =>
                      category == 'All categories' ||
                      (category == 'Eating out' && item.$1 == 'Coffee to go') ||
                      (category == 'Transport' && item.$1 == 'Bolt rides') ||
                      (category == 'Groceries' &&
                          ['Milk', 'Bread'].contains(item.$1)),
                ))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Expanded(child: Text(item.$1)),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: item.$2 / 11,
                        color: _green,
                        backgroundColor: _mint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('${item.$2}×'),
                  ],
                ),
              ),
            if (['Housing', 'Other'].contains(category))
              const Text('No purchases for this category.'),
          ],
        ),
      ),
      const Text('Suggestions', style: TextStyle(color: _muted)),
      _panel(
        const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.local_cafe_outlined, color: Colors.orange),
          title: Text('Coffee adds up to €42.90'),
          subtitle: Text(
            '11 cups this month. Brewing at home 3 days a week could save about €15.',
          ),
        ),
      ),
      _panel(
        const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.auto_awesome, color: _green),
          title: Text('Cheaper alternative'),
          subtitle: Text('Milk 1 L is €0.20 cheaper at Lidl than at Maxima.'),
        ),
      ),
    ];
  }

  List<Widget> reports() => [
    _panel(
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Email me a monthly report'),
        subtitle: const Text('Sent on the 1st to sasha@example.com'),
        value: _InsightsStore.emailReports,
        onChanged: (value) =>
            setState(() => _InsightsStore.emailReports = value),
      ),
    ),
    const Text('Past reports', style: TextStyle(color: _muted)),
    const SizedBox(height: 12),
    for (final i in [4, 3, 2, 1])
      _panel(
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.description_outlined, color: _green),
          title: Text('${_months[i]} 2026'),
          subtitle: Text(
            '${_money(_totals[i])} · ${[0, 46, 37, 44, 41][i]} expenses',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: Text('${_months[i]} 2026')),
                body: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      'Monthly spending: ${_money(_totals[i])}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    InsightChart(
                      chart: Visualisation(
                        name: 'Monthly report',
                        from: DateTime(2026, i + 6),
                        to: DateTime(2026, i + 7, 0),
                      ),
                    ),
                    for (var c = 0; c < _categories.length; c++)
                      ListTile(
                        title: Text(_categories[c]),
                        trailing: Text(
                          _money(
                            _totals[i] * [0.38, 0.25, 0.15, 0.10, 0.12][c],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
  ];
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

class VisualisationDetailsPage extends StatelessWidget {
  const VisualisationDetailsPage({super.key, required this.chart});
  final Visualisation chart;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(chart.name),
      actions: [
        IconButton(
          tooltip: 'Edit visualisation',
          onPressed: () => Navigator.pop(context, 'edit'),
          icon: const Icon(Icons.edit_outlined),
        ),
        IconButton(
          tooltip: 'Delete visualisation',
          onPressed: () => Navigator.pop(context, 'delete'),
          icon: const Icon(Icons.delete_outline, color: Colors.red),
        ),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Average per month',
                    style: TextStyle(color: _muted),
                  ),
                  Text(
                    _money(_totals.reduce((a, b) => a + b) / _totals.length),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  InsightChart(chart: chart),
                ],
              ),
            ),
            _panel(
              Column(
                children: [
                  for (int i = 5; i >= 0; i--)
                    ListTile(
                      title: Text(_months[i]),
                      trailing: Text(_money(_totals[i])),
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

class VisualisationFormPage extends StatefulWidget {
  const VisualisationFormPage({super.key, this.initial});
  final Visualisation? initial;
  @override
  State<VisualisationFormPage> createState() => _VisualisationFormPageState();
}

class _VisualisationFormPageState extends State<VisualisationFormPage> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text: widget.initial?.name ?? 'Spending by category',
  );
  late String type = widget.initial?.type ?? 'Donut';
  late DateTime from =
      widget.initial?.from ??
      DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime to =
      widget.initial?.to ??
      DateTime(DateTime.now().year, DateTime.now().month + 1, 0);
  late Set<String> categories = {...?widget.initial?.categories};
  String range = 'Custom';
  bool invalidDate = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> pick(bool start) async {
    final value = await showDatePicker(
      context: context,
      initialDate: start ? from : to,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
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

  @override
  Widget build(BuildContext context) => Scaffold(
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
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: const TextStyle(fontSize: 12),
                ),
                segments: const [
                  ButtonSegment(
                    value: 'Donut',
                    icon: Icon(Icons.pie_chart_outline),
                    label: Text('Donut'),
                  ),
                  ButtonSegment(
                    value: 'Bars',
                    icon: Icon(Icons.bar_chart),
                    label: Text('Bars'),
                  ),
                  ButtonSegment(
                    value: 'Line',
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
                        final now = DateTime.now();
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
                          to = DateTime(now.year, now.month + 1, 0);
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
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: categories.isEmpty,
                    onSelected: (_) => setState(() => categories.clear()),
                  ),
                  for (final c in _categories)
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
              const SizedBox(height: 48),
              FilledButton(
                onPressed: () {
                  final valid = form.currentState!.validate();
                  setState(() => invalidDate = to.isBefore(from));
                  if (valid && !invalidDate) {
                    Navigator.pop(
                      context,
                      Visualisation(
                        name: name.text.trim(),
                        type: type,
                        from: from,
                        to: to,
                        categories: {...categories},
                      ),
                    );
                  }
                },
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
  );
}

class InsightChart extends StatelessWidget {
  const InsightChart({super.key, required this.chart});
  final Visualisation chart;
  @override
  Widget build(BuildContext context) {
    final indexes = List.generate(5, (i) => i)
        .where(
          (i) =>
              chart.categories.isEmpty ||
              chart.categories.contains(_categories[i]),
        )
        .toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: chart.type == 'Donut'
          ? Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 145,
                    child: CustomPaint(
                      painter: _ChartPainter(type: 'Donut', indexes: indexes),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      for (final i in indexes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Icon(Icons.circle, size: 8, color: _colours[i]),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  _categories[i],
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              Text(
                                '${[38, 25, 15, 10, 12][i]}%',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              children: [
                SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _ChartPainter(type: chart.type, indexes: indexes),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (final label
                        in chart.type == 'Bars'
                            ? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                            : ['Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov'])
                      Text(
                        label,
                        style: const TextStyle(color: _muted, fontSize: 10),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({required this.type, required this.indexes});
  final String type;
  final List<int> indexes;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = true;
    if (type == 'Donut') {
      final rect = Rect.fromCircle(
        center: size.center(Offset.zero),
        radius: math.min(size.width, size.height) * .38,
      );
      final total = indexes.fold<double>(
        0,
        (sum, i) => sum + [38, 25, 15, 10, 12][i],
      );
      double start = -math.pi / 2;
      for (final i in indexes) {
        final sweep = [38, 25, 15, 10, 12][i] / total * math.pi * 2;
        paint
          ..color = _colours[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22;
        canvas.drawArc(
          rect,
          start + .025,
          math.max(0, sweep - .05),
          false,
          paint,
        );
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
    final values = type == 'Bars'
        ? [0.15, .65, .1, .42, .9, .3, .5]
        : [.60, .76, .53, .69, .65, .49];
    final factor = indexes.length / 5;
    if (type == 'Bars') {
      for (int i = 0; i < values.length; i++) {
        final width = size.width / values.length;
        final h = values[i] * (size.height - 12) * factor;
        paint
          ..style = PaintingStyle.fill
          ..color = i == 4 ? _green : const Color(0xFFC2DDD3);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              i * width + width * .2,
              size.height - h,
              width * .6,
              h,
            ),
            const Radius.circular(5),
          ),
          paint,
        );
      }
    } else {
      final path = Path();
      for (int i = 0; i < values.length; i++) {
        final x = i * size.width / (values.length - 1);
        final y = size.height * (1 - values[i] * factor);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      paint
        ..color = _green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawPath(path, paint);
      final area = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      paint
        ..color = _green.withValues(alpha: .10)
        ..style = PaintingStyle.fill;
      canvas.drawPath(area, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) => true;
}
