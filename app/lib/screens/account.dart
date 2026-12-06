import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import 'auth.dart';
import 'provider.dart';
import 'admin.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حسابي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
            child: Row(children: [
              const CircleAvatar(radius: 26, backgroundColor: Colors.white, child: Icon(Icons.person, color: AppColors.navy)),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(api.userName ?? 'مستخدم', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                Text(api.userPhone ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          _tile(context, Icons.receipt_long, 'الإيصالات', () async {
            final items = await api.myReceipts();
            if (!context.mounted) return;
            showModalBottomSheet(
              context: context,
              builder: (_) => ListView(
                padding: const EdgeInsets.all(16),
                children: items.isEmpty
                    ? [const Text('مفيش إيصالات لسه', style: TextStyle(color: AppColors.gray))]
                    : items.map((r) => ListTile(
                          title: Text('${r['receipt_no']}'),
                          subtitle: Text('${r['amount']} ج · ${r['order_code'] ?? ''}'),
                        )).toList(),
              ),
            );
          }),
          _tile(context, Icons.notifications_none, 'الإشعارات', () async {
            final items = await api.notifications();
            if (!context.mounted) return;
            showModalBottomSheet(
              context: context,
              builder: (_) => ListView(
                padding: const EdgeInsets.all(16),
                children: items.isEmpty
                    ? [const Text('مفيش إشعارات', style: TextStyle(color: AppColors.gray))]
                    : items.map((n) => ListTile(title: Text('${n['title']}'), subtitle: Text('${n['body'] ?? ''}'))).toList(),
              ),
            );
          }),
          _tile(context, Icons.storefront_outlined, 'وضع المزوّد', () {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProviderHomeScreen()));
          }),
          _tile(context, Icons.admin_panel_settings_outlined, 'لوحة الإدارة', () {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminScreen()));
          }),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.gray),
            onPressed: () async {
              await api.signOut();
              if (!context.mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
            },
            child: const Text('تسجيل خروج'),
          ),
          const SizedBox(height: 16),
          const Text('نسخة تجريبية 0.1 — البيانات تجريبية',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, IconData icon, String title, VoidCallback onTap) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: ListTile(
          leading: Icon(icon, color: AppColors.navy),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: const Icon(Icons.chevron_left, color: AppColors.gray),
          onTap: onTap,
        ),
      );
}
