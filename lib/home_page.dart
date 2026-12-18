import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'lists_pages.dart';
import 'setup_pages.dart';
import 'store.dart';
import 'teams_page.dart';
import 'ui.dart';

class _Item {
  final String label;
  final IconData icon;
  const _Item(this.label, this.icon);
}

const _items = [
  _Item('Resume Match', Icons.play_circle_outline),
  _Item('Tournaments', Icons.emoji_events_outlined),
  _Item('Add Team', Icons.group_add_outlined),
  _Item('Match History', Icons.history),
  _Item('Player Stats', Icons.bar_chart_rounded),
];

Widget _pageFor(String l) {
  switch (l) {
    case 'Start Match':
      return const StartMatchPage();
    case 'Resume Match':
      return const ResumePage();
    case 'Tournaments':
      return const TournamentsPage();
    case 'Add Team':
      return const TeamsPage();
    case 'Match History':
      return const HistoryPage();
    case 'Settings':
      return const SettingsPage();
    default:
      return const StatsPage();
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final GlobalKey<ScaffoldState> _key = GlobalKey<ScaffoldState>();
  DateTime? _last;

  void _back() {
    if (_key.currentState?.isDrawerOpen ?? false) {
      _key.currentState!.closeDrawer();
      return;
    }
    final now = DateTime.now();
    if (_last == null || now.difference(_last!) > const Duration(seconds: 2)) {
      _last = now;
      snack(context, 'Press back again to exit');
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        key: _key,
      appBar: AppBar(
        title: const Text('Cricket Scorer', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: const [ThemeButton()],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(children: [
                  Icon(Icons.sports_cricket, color: cs.primary, size: 28),
                  const SizedBox(width: 12),
                  const Text('Cricket Scorer',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                ]),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.sports_cricket),
                title: const Text('Start New Match'),
                onTap: () {
                  Navigator.pop(context);
                  go(context, const StartMatchPage());
                },
              ),
              for (final m in _items)
                ListTile(
                  leading: Icon(m.icon),
                  title: Text(m.label),
                  onTap: () {
                    Navigator.pop(context);
                    go(context, _pageFor(m.label));
                  },
                ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings'),
                onTap: () {
                  Navigator.pop(context);
                  go(context, _pageFor('Settings'));
                },
              ),
            ],
          ),
        ),
      ),
      body: LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 900 ? 5 : (box.maxWidth >= 600 ? 4 : 3);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SizedBox(
                  height: 58,
                  child: FilledButton.icon(
                    onPressed: () => go(context, const StartMatchPage()),
                    icon: const Icon(Icons.sports_cricket, size: 26),
                    label: const Text('Start New Match',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: cols,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.0,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final m in _items) _Tile(m, () => go(context, _pageFor(m.label))),
                  ],
                ),
                ListenableBuilder(
                  listenable: Store.i,
                  builder: (context, _) {
                    final all = Store.i.matches.reversed.toList();
                    final live = all.where((m) => !m.finished).toList();
                    final done = all.where((m) => m.finished).toList();
                    Widget title(String t) => Padding(
                          padding: const EdgeInsets.only(top: 22, bottom: 10),
                          child: Text(t,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                        );
                    Widget empty(String t) => Container(
                          padding: const EdgeInsets.symmetric(vertical: 26),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Center(child: Text(t, style: TextStyle(color: cs.outline))),
                        );
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      title('In Progress Matches'),
                      if (live.isEmpty) empty('No matches in progress'),
                      for (final m in live) MatchCard(m: m, onTap: () => openMatch(context, m)),
                      title('Completed Matches'),
                      if (done.isEmpty) empty('No completed matches yet'),
                      for (final m in done.take(10))
                        MatchCard(m: m, onTap: () => go(context, ScorecardPage(m))),
                      if (done.length > 10)
                        Center(
                          child: TextButton(
                              onPressed: () => go(context, const HistoryPage()),
                              child: const Text('View all matches')),
                        ),
                    ]);
                  },
                ),
              ],
            ),
          ),
        );
      }),
    ));
  }
}

class _Tile extends StatelessWidget {
  final _Item item;
  final VoidCallback onTap;
  const _Tile(this.item, this.onTap);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: cs.primary.withOpacity(0.14), shape: BoxShape.circle),
              child: Icon(item.icon, color: cs.primary, size: 24),
            ),
            const SizedBox(height: 10),
            Text(item.label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}
