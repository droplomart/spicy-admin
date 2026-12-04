import 'package:flutter/material.dart';

import 'api.dart';
import 'lang.dart';

const Color kRed = Color(0xFFD62027);

/// নতুন অর্ডার এলে বাড়বে, Orders পাতা এটা দেখে নিজেকে রিফ্রেশ করবে
final ValueNotifier<int> newOrderTick = ValueNotifier<int>(0);

ThemeData appTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: kRed, primary: kRed),
      appBarTheme: const AppBarTheme(
        backgroundColor: kRed,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
    );

/// নিচে ছোট বার্তা দেখানো (সার্ভারের মেসেজ অনুবাদ সহ)
void showMsg(BuildContext context, Object msg, {bool error = false}) {
  final text = msg is ApiException ? tr(msg.message) : tr(msg.toString());
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? Colors.red.shade700 : null,
    ));
}

/// "আপনি কি নিশ্চিত?" জিজ্ঞাসা
Future<bool> confirm(BuildContext context, String title) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(tr('are_you_sure')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('no'))),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('yes'))),
      ],
    ),
  );
  return r == true;
}

class Loading extends StatelessWidget {
  const Loading({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
}

/// ভুল হলে দেখানো + আবার চেষ্টা বোতাম
class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final msg = error is ApiException ? (error as ApiException).message : 'Something went wrong';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(tr(msg), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(tr('retry')),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyView({super.key, required this.text, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: Colors.grey),
              const SizedBox(height: 8),
              Text(text, style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
}

Color statusColor(String s) {
  switch (s) {
    case 'pending':
      return Colors.orange.shade700;
    case 'accepted':
      return Colors.blue.shade700;
    case 'cooking':
      return Colors.purple.shade600;
    case 'on_the_way':
      return Colors.teal.shade700;
    case 'delivered':
      return Colors.green.shade700;
    default:
      return Colors.grey.shade600;
  }
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: statusColor(status),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          Lang.I.status(status),
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        ),
      );
}

/// ড্যাশবোর্ডের সংখ্যার কার্ড
class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color),
                const SizedBox(height: 8),
                Text(value,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
                Text(title, style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
          ),
        ),
      );
}

num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

/// "2026-12-04 19:03:56" -> আজকের হলে "19:03", না হলে "04/12 19:03"
String shortTime(dynamic dt) {
  final d = DateTime.tryParse('${dt ?? ''}');
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  final now = DateTime.now();
  final time = '${two(d.hour)}:${two(d.minute)}';
  if (d.year == now.year && d.month == now.month && d.day == now.day) return time;
  return '${two(d.day)}/${two(d.month)} $time';
}
