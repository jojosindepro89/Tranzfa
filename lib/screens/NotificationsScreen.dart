import 'dart:async';

import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import '../services/PushNotificationService.dart';
import '../services/ApiService.dart';
import '../widgets/TranzfaUi.dart';
import 'SupportCenterScreen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _selectedFilter = 0;
  late final List<Map<String, dynamic>> _notifications;
  late final StreamSubscription<Map<String, dynamic>> _notificationSubscription;

  @override
  void initState() {
    super.initState();
    _notifications = PushNotificationService.received
        .map(_styleNotification)
        .toList();
    _loadNotifications();
    _notificationSubscription = PushNotificationService.messages.listen((item) {
      if (!mounted) return;
      setState(() => _notifications.insert(0, _styleNotification(item)));
    });
  }

  @override
  void dispose() {
    _notificationSubscription.cancel();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    final stored = await ApiService.fetchNotifications();
    if (!mounted || stored.isEmpty) return;
    setState(() {
      final localIds = _notifications.map((item) => item['id']?.toString()).toSet();
      _notifications.insertAll(0, stored
          .where((item) => !localIds.contains(item['id']?.toString()))
          .map(_styleNotification));
    });
  }

  Map<String, dynamic> _styleNotification(Map<String, dynamic> item) {
    final type = item['type']?.toString() ?? 'general';
    final icon = type == 'security'
        ? Iconsax.shield_tick
        : type == 'transfer'
            ? Iconsax.arrow_down_1
            : type == 'bills'
                ? Iconsax.flash_1
                : (type == 'grow' || type == 'yield')
                    ? Iconsax.trend_up
                    : Iconsax.notification;
    final iconColor = type == 'security'
        ? const Color(0xFFF59E0B)
        : (type == 'grow' || type == 'yield')
            ? const Color(0xFFE5B800)
            : const Color(0xFF00C88C);
    final receivedAt = item['receivedAt'] ?? item['createdAt'];
    final parsedTime = receivedAt is DateTime
        ? receivedAt
        : DateTime.tryParse(receivedAt?.toString() ?? '');
    return {
      ...item,
      'time': parsedTime == null ? 'Recently' : _formatTime(parsedTime),
      'icon': icon,
      'iconColor': iconColor,
      'bgColor': const Color(0xFF332004),
      'isRead': item['isRead'] == true,
    };
  }

  String _formatTime(DateTime time) {
    final difference = DateTime.now().difference(time);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes} min ago';
    if (difference.inDays < 1) return '${difference.inHours} hr ago';
    return '${time.day}/${time.month}/${time.year}';
  }

  Future<void> _markAllAsRead() async {
    final saved = await ApiService.markAllNotificationsRead();
    if (!mounted) return;
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update notifications. Check your connection and try again.')),
      );
      return;
    }
    setState(() {
      for (var n in _notifications) {
        n['isRead'] = true;
      }
    });
  }

  Future<void> _markRead(Map<String, dynamic> item) async {
    if (item['isRead'] == true) return;
    final id = int.tryParse(item['id']?.toString() ?? '');
    if (id == null || !await ApiService.markNotificationRead(id) || !mounted) return;
    setState(() => item['isRead'] = true);
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final isDark = t.isDark;
    final textColor = t.textPrimary;
    final subtextColor = t.textMuted;

    List<Map<String, dynamic>> filteredList = _notifications;
    if (_selectedFilter == 1) {
      filteredList = _notifications.where((n) => n['type'] == 'transfer' || n['type'] == 'bills').toList();
    } else if (_selectedFilter == 2) {
      filteredList = _notifications.where((n) => n['type'] == 'security').toList();
    } else if (_selectedFilter == 3) {
      filteredList = _notifications
          .where((n) => n['type'] == 'grow' || n['type'] == 'yield' || n['type'] == 'card')
          .toList();
    }

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'Notifications',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: _markAllAsRead,
                      child: Text(
                        'Mark all read',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textAccent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SupportCenterScreen(),
                        ),
                      ),
                      icon: TranzfaSvgIcon('call', size: 19, color: t.textAccent),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TranzfaSegmentedTabs(
                  tabs: const ['All', 'Payments', 'Security', 'Rewards'],
                  selectedIndex: _selectedFilter,
                  onChanged: (idx) => setState(() => _selectedFilter = idx),
                ),
              ),
              const SizedBox(height: 14),

              // ── NOTIFICATIONS FEED LIST ──
              Expanded(
                child: filteredList.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TranzfaSvgIcon('bell', size: 40, color: subtextColor),
                              const SizedBox(height: 14),
                              Text(
                                'You’re all caught up',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: textColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'New account and security notifications will appear here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: subtextColor,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                        itemCount: filteredList.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = filteredList[index];
                          final isRead = item['isRead'] == true;

                          return TranzfaSurfaceCard(
                            onTap: () => _markRead(item),
                            padding: const EdgeInsets.all(16),
                            borderColor: isRead ? null : t.jade.withValues(alpha: 0.45),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: t.tileDecoration(radius: 14),
                                  child: Icon(
                                    item['icon'],
                                    color: item['iconColor'] ?? t.textAccent,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item['title'],
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                color: textColor,
                                                fontSize: 14.5,
                                                fontWeight: isRead ? FontWeight.w500 : FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          if (!isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: t.jade,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item['body'],
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          color: isDark ? t.textMuted : t.textPrimary.withValues(alpha: 0.8),
                                          fontSize: 12.5,
                                          height: 1.35,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item['time'],
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          color: subtextColor,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
