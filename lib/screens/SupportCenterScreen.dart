import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/AiService.dart';
import '../services/AiVoiceBridge.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaUi.dart';

/// 24/7 Digital-Only Support Center featuring an interactive In-App Call Center
/// (with carrier dialer fallback solely for poor internet) and an AI-assisted
/// query generator & composer for `support@tranzfa.ng`.
class SupportCenterScreen extends StatefulWidget {
  final bool openInAppCallOnStart;

  const SupportCenterScreen({
    super.key,
    this.openInAppCallOnStart = false,
  });

  @override
  State<SupportCenterScreen> createState() => _SupportCenterScreenState();
}

class _SupportCenterScreenState extends State<SupportCenterScreen> {
  static const String _supportPhoneDisplay = '+234 700 872 6932';
  static const String _supportPhoneDial = '+2347008726932';
  static const String _supportEmail = 'support@tranzfa.ng';

  static const List<String> _quickQueries = [
    'Pending NIP transfer reversal',
    'Failed bill or airtime payment',
    'Upgrade KYC tier limit',
    'Card declined or frozen',
    'Update phone or email',
  ];

  final GlobalKey _emailSectionKey = GlobalKey();
  final TextEditingController _queryPromptController = TextEditingController();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  bool _isGeneratingEmail = false;
  bool _isSendingEmail = false;
  String _selectedCategory = 'Account & App Support';
  String? _lastSentTicketId;
  List<Map<String, String>> _suggestedQueries = const [];

  @override
  void initState() {
    super.initState();
    _loadDefaultQueries();
    if (ApiService.hasLiveSession) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Provider.of<BankingService>(context, listen: false)
              .refreshSupportHistory();
        }
      });
    }
    if (widget.openInAppCallOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openInAppCallSheet();
      });
    }
  }

  @override
  void dispose() {
    _queryPromptController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _loadDefaultQueries() async {
    final bank = Provider.of<BankingService>(context, listen: false);
    final res = await AiService.generateSupportEmailDraft(
      query: 'General digital banking support',
      bank: bank,
    );
    if (!mounted) return;
    final draft = res['draft'];
    if (draft is Map<String, dynamic>) {
      final suggestions = _parseSuggestions(draft['suggestedQueries']);
      setState(() {
        _suggestedQueries = suggestions;
      });
    }
  }

  List<Map<String, String>> _parseSuggestions(dynamic raw) {
    final out = <Map<String, String>>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final q = item['question']?.toString().trim() ?? '';
          final a = item['answer']?.toString().trim() ?? '';
          if (q.isNotEmpty && a.isNotEmpty) {
            out.add({'question': q, 'answer': a});
          }
        }
      }
    }
    return out;
  }

  Future<void> _generateSupportEmail({String? presetQuery}) async {
    if (presetQuery != null) {
      _queryPromptController.text = presetQuery;
    }
    final query = _queryPromptController.text.trim().isEmpty
        ? 'Help me draft a support enquiry for my Tranzfa Naira account'
        : _queryPromptController.text.trim();

    final bank = Provider.of<BankingService>(context, listen: false);
    setState(() {
      _isGeneratingEmail = true;
      _lastSentTicketId = null;
    });

    final res = await AiService.generateSupportEmailDraft(
      query: query,
      bank: bank,
    );
    if (!mounted) return;

    final draft = res['draft'];
    if (draft is Map<String, dynamic>) {
      setState(() {
        _isGeneratingEmail = false;
        _selectedCategory =
            draft['category']?.toString() ?? 'Account & App Support';
        _subjectController.text = draft['subject']?.toString() ?? '';
        _bodyController.text = draft['body']?.toString() ?? '';
        _suggestedQueries = _parseSuggestions(draft['suggestedQueries']);
      });
    } else {
      setState(() => _isGeneratingEmail = false);
    }
  }

  Future<void> _focusEmailAssistant() async {
    final ctx = _emailSectionKey.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
    if (!mounted) return;
    if (_subjectController.text.trim().isEmpty &&
        _bodyController.text.trim().isEmpty) {
      await _generateSupportEmail(
        presetQuery: _queryPromptController.text.trim().isNotEmpty
            ? _queryPromptController.text.trim()
            : 'General Tranzfa account or transfer support enquiry',
      );
    }
  }

  Future<void> _sendSupportEmail() async {
    final subject = _subjectController.text.trim();
    final body = _bodyController.text.trim();
    if (subject.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tap Generate Queries & Email or write a subject and message first.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSendingEmail = true);
    final bank = Provider.of<BankingService>(context, listen: false);
    final ticketId = await bank.submitSupportEmailTicketAsync(
      subject: subject,
      category: _selectedCategory,
      messageBody: body,
    );
    if (!mounted) return;

    setState(() {
      _isSendingEmail = false;
      if (ticketId != null) {
        _lastSentTicketId = ticketId;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ticketId != null
              ? 'Email sent to $_supportEmail • Reference $ticketId'
              : 'Could not send support ticket. Please check connection.',
        ),
      ),
    );
  }

  Future<void> _openExternalMailApp() async {
    final subject = _subjectController.text.trim().isEmpty
        ? 'Tranzfa Support Enquiry'
        : _subjectController.text.trim();
    final body = _bodyController.text.trim();
    final uri = Uri(
      scheme: 'mailto',
      path: _supportEmail,
      queryParameters: {
        'subject': subject,
        if (body.isNotEmpty) 'body': body,
      },
    );
    try {
      final launched = await launchUrl(uri);
      if (!launched && mounted) {
        await Clipboard.setData(const ClipboardData(text: _supportEmail));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Copied $_supportEmail to clipboard.'),
          ),
        );
      }
    } catch (_) {
      await Clipboard.setData(const ClipboardData(text: _supportEmail));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Copied $_supportEmail to clipboard.'),
        ),
      );
    }
  }

  Future<void> _dialCarrierFallback() async {
    final uri = Uri(scheme: 'tel', path: _supportPhoneDial);
    try {
      final launched = await launchUrl(uri);
      if (!launched && mounted) {
        await Clipboard.setData(const ClipboardData(text: _supportPhoneDisplay));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Copied $_supportPhoneDisplay for carrier call.'),
          ),
        );
      }
    } catch (_) {
      await Clipboard.setData(const ClipboardData(text: _supportPhoneDisplay));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Copied $_supportPhoneDisplay for carrier call.'),
        ),
      );
    }
  }

  void _openInAppCallSheet() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _InAppCallScreen(
          phoneDisplay: _supportPhoneDisplay,
          onCarrierFallback: _dialCarrierFallback,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bank = Provider.of<BankingService>(context);
    final tickets = bank.disputeTickets;

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Support Center'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeroSupportCard(t),
                      const SizedBox(height: 18),
                      _sectionLabel(t, 'IN-APP VOICE CALL CENTER'),
                      const SizedBox(height: 10),
                      _buildInAppCallCard(t),
                      const SizedBox(height: 20),
                      Container(
                        key: _emailSectionKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionLabel(
                              t,
                              'SUPPORT EMAIL & AI QUERY ASSISTANT',
                            ),
                            const SizedBox(height: 10),
                            _buildAiEmailComposerCard(t),
                          ],
                        ),
                      ),
                      if (tickets.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        _sectionLabel(t, 'RECENT SUPPORT TICKETS'),
                        const SizedBox(height: 10),
                        ...tickets.take(4).map(
                              (ticket) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: TranzfaSurfaceCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: t.iconBadgeDecoration(
                                          radius: 10,
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Iconsax.message_tick,
                                          size: 16,
                                          color: t.iconColor,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              ticket.reference,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                color: t.textPrimary,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${ticket.id} • ${ticket.category}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                color: t.textMuted,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: t.jade.withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          ticket.status ==
                                                  'SENT TO SUPPORT@TRANZFA.NG'
                                              ? 'SENT'
                                              : ticket.status,
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            color: t.jade,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(TranzfaTokens t, String label) {
    return Text(
      label,
      style: TextStyle(
        fontFamily: 'Inter',
        color: t.textMuted,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _buildHeroSupportCard(TranzfaTokens t) {
    return TranzfaGradientCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
            child: const Text(
              '100% ONLINE BANK • NO BRANCH QUEUES',
              style: TextStyle(
                fontFamily: 'Inter',
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '24/7 Digital Support Center',
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Call our in-app voice desk or tap our email below to generate AI support queries and reach us right away.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _heroChannelTile(
                  key: const Key('supportCallPhoneTile'),
                  icon: Iconsax.call_calling,
                  badge: 'In-App Call',
                  title: 'Support Phone',
                  value: _supportPhoneDisplay,
                  isPrimary: true,
                  onTap: _openInAppCallSheet,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _heroChannelTile(
                  key: const Key('supportEmailTile'),
                  icon: Iconsax.sms_edit,
                  badge: 'AI Query & Mail',
                  title: 'Support Email',
                  value: _supportEmail,
                  isPrimary: false,
                  onTap: _focusEmailAssistant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroChannelTile({
    Key? key,
    required IconData icon,
    required String badge,
    required String title,
    required String value,
    required bool isPrimary,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: isPrimary ? AppTheme.brandButtonGradient : null,
          color: isPrimary ? null : Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: isPrimary ? 0.28 : 0.18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    badge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 10.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInAppCallCard(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: t.iconBadgeDecoration(radius: 13),
                alignment: Alignment.center,
                child: Icon(Iconsax.headphone, size: 20, color: t.iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _supportPhoneDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Calls connect inside the app over Wi-Fi or data. Carrier call is used only if network is poor.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textMuted,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TranzfaPrimaryButton(
            label: 'Call Support In-App',
            iconName: 'call',
            height: 48,
            onPressed: _openInAppCallSheet,
          ),
        ],
      ),
    );
  }

  Widget _buildAiEmailComposerCard(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: t.iconBadgeDecoration(radius: 12),
                alignment: Alignment.center,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: t.iconColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Email $_supportEmail',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Tap any common issue or describe yours — AI generates queries & drafts your email.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickQueries.map((q) {
              return GestureDetector(
                onTap: _isGeneratingEmail
                    ? null
                    : () => _generateSupportEmail(presetQuery: q),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: t.border),
                  ),
                  child: Text(
                    q,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _queryPromptController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'What issue do you want to ask about?',
              hintText:
                  'e.g. My NIP transfer shows pending after debit, please check.',
            ),
          ),
          const SizedBox(height: 10),
          TranzfaPrimaryButton(
            label: _isGeneratingEmail
                ? 'Generating Queries & Draft...'
                : 'Generate Queries & Email with AI',
            isLoading: _isGeneratingEmail,
            height: 46,
            onPressed: _isGeneratingEmail ? null : _generateSupportEmail,
          ),
          if (_suggestedQueries.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'AI Suggested Queries & Quick Help',
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ..._suggestedQueries.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _generateSupportEmail(
                    presetQuery: item['question'],
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: t.tileDecoration(radius: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item['question'] ?? '',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Use Query',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.sapphireLink,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item['answer'] ?? '',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textMuted,
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _subjectController,
            decoration: const InputDecoration(
              labelText: 'Email Subject',
              hintText: 'Generated subject appears here',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _bodyController,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Message to $_supportEmail',
              hintText: 'Generated support email message appears here',
            ),
          ),
          if (_lastSentTicketId != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.jade.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.jade.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Iconsax.tick_circle, color: t.jade, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Support email logged for $_supportEmail ($_lastSentTicketId).',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          TranzfaPrimaryButton(
            label: _isSendingEmail ? 'Sending...' : 'Send Email to $_supportEmail',
            isLoading: _isSendingEmail,
            height: 48,
            onPressed: _isSendingEmail ? null : _sendSupportEmail,
          ),
          const SizedBox(height: 8),
          TranzfaSecondaryButton(
            label: 'Open in Mail App',
            height: 44,
            onPressed: _openExternalMailApp,
          ),
        ],
      ),
    );
  }
}

class _InAppCallScreen extends StatefulWidget {
  final String phoneDisplay;
  final VoidCallback onCarrierFallback;

  const _InAppCallScreen({
    required this.phoneDisplay,
    required this.onCarrierFallback,
  });

  @override
  State<_InAppCallScreen> createState() => _InAppCallScreenState();
}

class _InAppCallScreenState extends State<_InAppCallScreen> {
  final AiVoiceRecorder _voiceProbe = DeviceAiVoiceRecorder();

  Timer? _connectTimer;
  Timer? _callTicker;

  String _callState = 'Connecting In-App Voice...';
  String? _activeCallRef;
  bool _isConnected = false;
  bool _isMuted = false;
  bool _isSpeakerOn = true;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _startInAppCall();
  }

  @override
  void dispose() {
    _connectTimer?.cancel();
    _callTicker?.cancel();
    if (_activeCallRef != null) {
      unawaited(ApiService.endSupportCall(
        callReference: _activeCallRef!,
        durationSeconds: _elapsedSeconds,
      ));
    }
    _voiceProbe.dispose();
    super.dispose();
  }

  void _startInAppCall() {
    _connectTimer?.cancel();
    _callTicker?.cancel();
    setState(() {
      _isConnected = false;
      _elapsedSeconds = 0;
      _callState = 'Connecting In-App Voice...';
    });

    if (ApiService.hasLiveSession) {
      unawaited(ApiService.startSupportCall().then((session) {
        final ref = session['callReference']?.toString();
        if (ref != null && ref.isNotEmpty) {
          _activeCallRef = ref;
        }
      }));
    }

    _connectTimer = Timer(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      setState(() {
        _isConnected = true;
        _callState = _activeCallRef != null
            ? 'Connected • $_activeCallRef'
            : 'Connected';
      });
      _callTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsedSeconds++);
      });
    });
  }

  Future<void> _toggleMute() async {
    if (_isMuted) {
      try {
        await _voiceProbe.hasPermission();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _isMuted = !_isMuted);
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);

    return Scaffold(
      backgroundColor: AppTheme.tranzfaNavy,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppTheme.brandPanelGradient,
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: TranzfaOrbitalWavesPainter(opacity: 0.16),
                ),
              ),
            ),
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CallBackdropPatternPainter(),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: _isConnected
                                        ? const Color(0xFF4ADE80)
                                        : AppTheme.sapphireSoft,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                const Flexible(
                                  child: Text(
                                    'Encrypted In-App Voice',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Close call screen',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      width: 124,
                      height: 124,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          gradient: AppTheme.brandButtonGradient,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.38),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.sapphireGlow.withValues(alpha: 0.35),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Iconsax.call_calling,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Tranzfa In-App Call Center',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.phoneDisplay,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _isConnected
                            ? t.jade.withValues(alpha: 0.32)
                            : Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        _isConnected
                            ? '$_callState • ${_formatDuration(_elapsedSeconds)}'
                            : _callState,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _fullCallControlBtn(
                          icon: _isMuted
                              ? Iconsax.microphone_slash
                              : Iconsax.microphone_2,
                          label: _isMuted ? 'Unmute' : 'Mute',
                          active: _isMuted,
                          onTap: _toggleMute,
                        ),
                        const SizedBox(width: 28),
                        _fullCallControlBtn(
                          icon: _isSpeakerOn
                              ? Iconsax.volume_high
                              : Iconsax.volume_low,
                          label: 'Speaker',
                          active: _isSpeakerOn,
                          onTap: () =>
                              setState(() => _isSpeakerOn = !_isSpeakerOn),
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Column(
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: t.crimson,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: t.crimson.withValues(alpha: 0.45),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.call_end_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                          const SizedBox(height: 7),
                          const Text(
                            'End',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Iconsax.wifi,
                            color: Colors.white.withValues(alpha: 0.85),
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Poor internet? Switch to outside carrier (uses your personal call credit).',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  widget.onCarrierFallback();
                                },
                                style: TextButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppTheme.tranzfaBlue,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Switch Carrier',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (ApiService.hasLiveSession)
                                TextButton(
                                  onPressed: () async {
                                    final messenger = ScaffoldMessenger.of(context);
                                    final res = await ApiService.requestSupportCallback(
                                      reason: 'Poor network during in-app call',
                                    );
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          res['success'] == true
                                              ? 'Callback ${res['data']?['callReference'] ?? ''} scheduled.'
                                              : (res['message']?.toString() ?? 'Callback request failed.'),
                                        ),
                                      ),
                                    );
                                  },
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    minimumSize: const Size(0, 28),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Request Callback',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fullCallControlBtn({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: active
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: active ? 1.0 : 0.25),
              ),
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              color: active ? AppTheme.tranzfaBlue : Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CallBackdropPatternPainter extends CustomPainter {
  const _CallBackdropPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final arcPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    final topRight = Offset(size.width * 0.9, size.height * 0.15);
    for (int i = 1; i <= 5; i++) {
      canvas.drawCircle(topRight, 58.0 * i, arcPaint);
    }

    final bottomLeft = Offset(size.width * 0.1, size.height * 0.84);
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(bottomLeft, 52.0 * i, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
