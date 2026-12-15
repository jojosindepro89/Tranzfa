import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/AiAttachmentBridge.dart';
import '../services/AiService.dart';
import '../services/AiVoiceBridge.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';
import 'BillsScreen.dart';
import 'DashboardScreen.dart';
import 'InvoiceGeneratorScreen.dart';
import 'TransactionHistoryScreen.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({
    super.key,
    this.voiceRecorder,
    this.voicePlayer,
    this.attachmentPicker,
  });

  final AiVoiceRecorder? voiceRecorder;
  final AiVoicePlayer? voicePlayer;
  final AiAttachmentPicker? attachmentPicker;

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late final AiVoiceRecorder _recorder =
      widget.voiceRecorder ?? DeviceAiVoiceRecorder();
  late final AiVoicePlayer _player =
      widget.voicePlayer ?? DeviceAiVoicePlayer();
  late final AiAttachmentPicker _attachmentPicker =
      widget.attachmentPicker ?? DeviceAiAttachmentPicker();

  final List<AiChatAttachment> _pendingAttachments = [];
  final List<Map<String, dynamic>> _messages = [];

  StreamSubscription<bool>? _playerSub;
  Timer? _recordTimer;

  bool _isLoading = false;
  String _loadingLabel = 'Thinking...';
  bool? _includeAccountData;
  bool _isChoosingPrivacy = false;
  bool _voiceRepliesEnabled = true;
  bool _isRecording = false;
  int _recordingSeconds = 0;
  bool _hasTypedText = false;
  String? _playingMessageId;
  bool _isPlayingAudio = false;
  String? _synthesizingMessageId;
  String? _copiedMessageId;
  AiInsightData? _liveInsight;

  @override
  void initState() {
    super.initState();
    _includeAccountData = AiService.cachedConsentChoice;
    _inputController.addListener(_handleInputChanged);
    _playerSub = _player.playingStream.listen((playing) {
      if (!mounted) return;
      setState(() {
        _isPlayingAudio = playing;
        if (!playing) {
          _playingMessageId = null;
        }
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _hydrateContext();
    });
  }

  void _handleInputChanged() {
    final hasText = _inputController.text.trim().isNotEmpty;
    if (hasText != _hasTypedText && mounted) {
      setState(() => _hasTypedText = hasText);
    }
  }

  String _nextId() => 'msg${DateTime.now().microsecondsSinceEpoch}';

  void _navigateBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
    );
  }

  Future<void> _hydrateContext() async {
    if (!mounted) return;
    final bankService = Provider.of<BankingService>(context, listen: false);
    final savedConsent = await AiService.getSavedConsent();
    final insight = await AiService.getDashboardInsight(bankService);
    if (!mounted) return;
    setState(() {
      if (savedConsent != null) {
        _includeAccountData = savedConsent;
      }
      _liveInsight = insight;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<bool> _chooseAiDataSharing({bool forcePrompt = false}) async {
    if (!forcePrompt && _includeAccountData != null) return true;
    if (_isChoosingPrivacy) return false;
    _isChoosingPrivacy = true;

    final t = TranzfaTokens.of(context);
    final includeAccountData = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: t.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Choose what Tranzfa AI can use',
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Your message and recent chat context are used by Tranzfa AI to generate a reply. You can also allow Tranzfa to share an anonymized snapshot (balances, transfer limits, KYC tier, and bill category totals, without account numbers or PINs). You can change this choice anytime.',
          style: TextStyle(color: t.textMuted, fontSize: 13.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Chat only', style: TextStyle(color: t.textMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: t.jade,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Share account data'),
          ),
        ],
      ),
    );

    if (!mounted || includeAccountData == null) {
      _isChoosingPrivacy = false;
      return false;
    }

    final saved = await AiService.saveConsent(includeAccountData);
    if (!mounted) return false;
    _isChoosingPrivacy = false;

    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not save your AI privacy choice. Please try again.',
          ),
        ),
      );
      return false;
    }

    final bankService = Provider.of<BankingService>(context, listen: false);
    setState(() => _includeAccountData = includeAccountData);
    final refreshedInsight =
        await AiService.getDashboardInsight(bankService, forceRefresh: true);
    if (mounted) {
      setState(() => _liveInsight = refreshedInsight);
    }
    return true;
  }

  List<Map<String, String>> _buildHistory({int skipRecent = 1}) {
    final textItems = _messages
        .where((item) => item['text'] is String && item['isUser'] is bool)
        .toList();
    return textItems.reversed
        .skip(skipRecent)
        .take(12)
        .toList()
        .reversed
        .map(
          (item) => {
            'role': item['isUser'] == true ? 'user' : 'assistant',
            'content': item['text']!.toString(),
          },
        )
        .toList();
  }

  Future<void> _sendMessage(String text) async {
    if ((text.trim().isEmpty && _pendingAttachments.isEmpty) || _isLoading) {
      return;
    }
    if (!await _chooseAiDataSharing() || !mounted) return;

    final bankService = Provider.of<BankingService>(context, listen: false);
    final attachments = List<AiChatAttachment>.from(_pendingAttachments);
    final userPrompt = text.trim();
    final displayPrompt = userPrompt.isNotEmpty
        ? userPrompt
        : 'Attached ${attachments.length} file${attachments.length == 1 ? '' : 's'}';

    setState(() {
      _messages.add({
        'id': _nextId(),
        'isUser': true,
        'text': displayPrompt,
        if (attachments.isNotEmpty) 'attachments': attachments,
      });
      _pendingAttachments.clear();
      _inputController.clear();
      _isLoading = true;
      _loadingLabel =
          attachments.isNotEmpty ? 'Reviewing attachment...' : 'Thinking...';
    });
    _scrollToBottom();

    final res = await AiService.sendChat(
      message: userPrompt,
      history: _buildHistory(skipRecent: 1),
      bank: bankService,
      includeAccountData: _includeAccountData,
      attachments: attachments,
    );

    if (!mounted) return;
    final cleanReply = AiService.cleanReplyText(
      (res['success'] == true && res['reply'] != null)
          ? res['reply'].toString()
          : (res['message']?.toString() ??
              'Tranzfa AI is temporarily unavailable. Check your connection and try again.'),
    );

    setState(() {
      _isLoading = false;
      _messages.add({
        'id': _nextId(),
        'isUser': false,
        'text': cleanReply,
      });
      if (res['card'] != null && res['card'] is Map<String, dynamic>) {
        _messages.add(res['card'] as Map<String, dynamic>);
      }
    });
    _scrollToBottom();
  }

  void _addAttachments(List<AiChatAttachment> items) {
    if (items.isEmpty) return;
    setState(() {
      for (final item in items) {
        if (_pendingAttachments.length >= 4) break;
        _pendingAttachments.add(item);
      }
    });
    if (items.length > 4 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can attach up to 4 files per message.'),
        ),
      );
    }
  }

  Future<void> _openAttachmentSheet() async {
    if (_isLoading || _isRecording) return;
    final t = TranzfaTokens.of(context);

    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: t.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Attach image or document',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Receipts, screenshots, PDF statements, CSV, or text files (max 8 MB each)',
                  style: TextStyle(color: t.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                ListTile(
                  key: const Key('attachGalleryOpt'),
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: t.jade.withValues(alpha: 0.14),
                    child: Icon(Iconsax.gallery, color: t.jade, size: 18),
                  ),
                  title: Text(
                    'Photo Library',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Select an image from your gallery',
                    style: TextStyle(color: t.textMuted, fontSize: 12),
                  ),
                  onTap: () => Navigator.of(sheetCtx).pop('gallery'),
                ),
                ListTile(
                  key: const Key('attachCameraOpt'),
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: t.sapphireLink.withValues(alpha: 0.16),
                    child: Icon(Iconsax.camera, color: t.iconColor, size: 18),
                  ),
                  title: Text(
                    'Take Photo',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Capture a receipt or document photo',
                    style: TextStyle(color: t.textMuted, fontSize: 12),
                  ),
                  onTap: () => Navigator.of(sheetCtx).pop('camera'),
                ),
                ListTile(
                  key: const Key('attachDocsOpt'),
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: t.surface,
                    child: Icon(Iconsax.document_upload, color: t.jade, size: 18),
                  ),
                  title: Text(
                    'Documents & PDF',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Choose PDF, CSV, TXT, or JSON files',
                    style: TextStyle(color: t.textMuted, fontSize: 12),
                  ),
                  onTap: () => Navigator.of(sheetCtx).pop('document'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!mounted || choice == null) return;
    await _pickAttachmentDirect(choice);
  }

  Future<void> _pickAttachmentDirect(String choice) async {
    final bank = Provider.of<BankingService>(context, listen: false);
    bank.setSuppressLifecycleLock(true);
    try {
      if (choice == 'gallery') {
        final img = await _attachmentPicker.pickImageFromGallery();
        if (img != null) _addAttachments([img]);
      } else if (choice == 'camera') {
        final photo = await _attachmentPicker.capturePhoto();
        if (photo != null) _addAttachments([photo]);
      } else if (choice == 'document') {
        final docs = await _attachmentPicker.pickDocuments();
        _addAttachments(docs);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Could not attach selected file. Check size and format.'),
        ),
      );
    } finally {
      bank.setSuppressLifecycleLock(false);
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_isLoading || _isRecording) return;
    if (!await _chooseAiDataSharing() || !mounted) return;

    final allowed = await _recorder.hasPermission();
    if (!mounted) return;
    if (!allowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Allow microphone permission to record voice notes with Tranzfa AI.',
          ),
        ),
      );
      return;
    }

    await _player.stop();
    try {
      await _recorder.startRecording();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not start voice recording on this device.'),
        ),
      );
      return;
    }

    if (!mounted) return;
    setState(() {
      _isRecording = true;
      _recordingSeconds = 0;
    });
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_isRecording) {
        timer.cancel();
        return;
      }
      setState(() => _recordingSeconds++);
    });
  }

  Future<void> _cancelVoiceRecording() async {
    _recordTimer?.cancel();
    await _recorder.cancelRecording();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _recordingSeconds = 0;
    });
  }

  Future<void> _stopAndSendVoiceNote() async {
    if (!_isRecording || _isLoading) return;
    _recordTimer?.cancel();
    final recordedSec = _recordingSeconds > 0 ? _recordingSeconds : 1;
    final audioBytes = await _recorder.stopRecording();
    if (!mounted) return;

    setState(() {
      _isRecording = false;
      _recordingSeconds = 0;
    });

    if (audioBytes == null || audioBytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voice note was empty. Tap the mic and speak clearly.'),
        ),
      );
      return;
    }

    final bankService = Provider.of<BankingService>(context, listen: false);
    final userMsgId = _nextId();
    final historySnapshot = _buildHistory(skipRecent: 0);

    setState(() {
      _messages.add({
        'id': userMsgId,
        'isUser': true,
        'isVoiceNote': true,
        'durationSeconds': recordedSec,
        'audioBytes': audioBytes,
        'mimeType': 'audio/mp4',
        'text': 'Transcribing voice note...',
      });
      _isLoading = true;
      _loadingLabel = 'Listening...';
    });
    _scrollToBottom();

    final res = await AiService.sendVoiceNoteConversation(
      audioBytes: audioBytes,
      history: historySnapshot,
      bank: bankService,
      includeAccountData: _includeAccountData,
      includeSpokenReply: _voiceRepliesEnabled,
    );

    if (!mounted) return;

    final transcript = res['transcript']?.toString().trim() ?? '';
    final idx = _messages.indexWhere((m) => m['id'] == userMsgId);
    if (idx >= 0) {
      _messages[idx] = {
        ..._messages[idx],
        'text': transcript.isNotEmpty ? transcript : 'Voice note',
      };
    }

    if (res['success'] == true && res['reply'] != null) {
      final replyText = AiService.cleanReplyText(res['reply'].toString());
      final replyBytes = res['audioBytes'] as Uint8List?;
      final replyMsgId = _nextId();

      setState(() {
        _isLoading = false;
        _messages.add({
          'id': replyMsgId,
          'isUser': false,
          'isVoiceNote': replyBytes != null && replyBytes.isNotEmpty,
          'text': replyText,
          if (replyBytes != null && replyBytes.isNotEmpty)
            'audioBytes': replyBytes,
          'mimeType': 'audio/mpeg',
        });
      });
      _scrollToBottom();

      if (replyBytes != null && replyBytes.isNotEmpty && _voiceRepliesEnabled) {
        await _toggleAudioPlayback(
          replyMsgId,
          replyBytes,
          mimeType: 'audio/mpeg',
        );
      }
    } else {
      final errMsg = AiService.cleanReplyText(
        res['message']?.toString() ??
            'Could not process the voice note. Please try again.',
      );
      setState(() {
        _isLoading = false;
        _messages.add({
          'id': _nextId(),
          'isUser': false,
          'text': errMsg,
        });
      });
      _scrollToBottom();
    }
  }

  Future<void> _toggleAudioPlayback(
    String messageId,
    Uint8List? bytes, {
    String? textFallback,
    String mimeType = 'audio/mpeg',
  }) async {
    if (_playingMessageId == messageId && _isPlayingAudio) {
      await _player.pause();
      if (mounted) {
        setState(() {
          _isPlayingAudio = false;
          _playingMessageId = null;
        });
      }
      return;
    }

    Uint8List? playable = bytes;
    if ((playable == null || playable.isEmpty) &&
        textFallback != null &&
        textFallback.trim().isNotEmpty) {
      setState(() => _synthesizingMessageId = messageId);
      playable = await AiService.synthesizeSpeech(textFallback);
      if (!mounted) return;
      setState(() => _synthesizingMessageId = null);
      if (playable != null && playable.isNotEmpty) {
        final idx = _messages.indexWhere((m) => m['id'] == messageId);
        if (idx >= 0) {
          _messages[idx] = {
            ..._messages[idx],
            'audioBytes': playable,
            'mimeType': 'audio/mpeg',
          };
        }
      }
    }

    if (playable == null || playable.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Voice audio is unavailable for this message.'),
          ),
        );
      }
      return;
    }

    setState(() {
      _playingMessageId = messageId;
      _isPlayingAudio = true;
    });
    try {
      await _player.playBytes(playable, mimeType: mimeType);
    } catch (_) {
      if (mounted) {
        setState(() {
          _playingMessageId = null;
          _isPlayingAudio = false;
        });
      }
    }
  }

  Future<void> _copyMessage(String msgId, String text) async {
    final clean = AiService.cleanReplyText(text);
    if (clean.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: clean));
    if (!mounted) return;
    setState(() => _copiedMessageId = msgId);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _copiedMessageId == msgId) {
        setState(() => _copiedMessageId = null);
      }
    });
  }

  String _formatDuration(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _resetChat() {
    if (_isLoading || _isRecording) return;
    _player.stop();
    setState(() {
      _playingMessageId = null;
      _isPlayingAudio = false;
      _copiedMessageId = null;
      _messages.clear();
    });
  }

  void _openInsightAction(String route) {
    Widget? destination;
    switch (route) {
      case 'bills':
        destination = const BillsScreen();
        break;
      case 'invoice':
        destination = const InvoiceGeneratorScreen();
        break;
      case 'transactions':
        destination = const TransactionHistoryScreen();
        break;
      default:
        destination = null;
    }
    if (destination != null) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => destination!),
      );
      return;
    }
    _sendMessage(
      'Summarize my current Naira wallet balance, daily limit, and spending pace.',
    );
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _playerSub?.cancel();
    _inputController.removeListener(_handleInputChanged);
    _inputController.dispose();
    _scrollController.dispose();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final insight =
        _liveInsight ?? AiService.buildLocalSnapshotInsight(bankService);
    final privacyLabel = _includeAccountData == true
        ? 'Snapshot On'
        : (_includeAccountData == false ? 'Chat Only' : 'Set Privacy');

    return Scaffold(
      backgroundColor: t.bg,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: t.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 12,
        title: Row(
          children: [
            GestureDetector(
              key: const Key('aiBackBtn'),
              onTap: _navigateBack,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.border),
                ),
                child: Center(
                  child: TranzfaSvgIcon('back', size: 18, color: t.textPrimary),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Tranzfa AI',
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 16,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: InkWell(
                key: const Key('aiPrivacyBtn'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => _chooseAiDataSharing(forcePrompt: true),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _includeAccountData == true
                        ? t.jade.withValues(alpha: 0.14)
                        : t.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _includeAccountData == true
                          ? t.jade.withValues(alpha: 0.5)
                          : t.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TranzfaSvgIcon(
                        'lock',
                        size: 11,
                        color: _includeAccountData == true
                            ? t.jade
                            : (_includeAccountData == false
                                ? t.textMuted
                                : t.sapphireLink),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          privacyLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _includeAccountData == true
                                ? t.jade
                                : t.textPrimary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('aiNewChatBtn'),
            tooltip: 'New chat',
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            icon: Icon(
              Iconsax.edit_2,
              color: _messages.isEmpty ? t.textMuted : t.textPrimary,
              size: 19,
            ),
            onPressed: _messages.isEmpty ? null : _resetChat,
          ),
          PopupMenuButton<String>(
            key: const Key('aiMoreMenuBtn'),
            tooltip: 'Options',
            icon: Icon(Icons.more_horiz_rounded, color: t.textPrimary, size: 21),
            color: t.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: t.border),
            ),
            onSelected: (value) {
              if (value == 'voice') {
                setState(() => _voiceRepliesEnabled = !_voiceRepliesEnabled);
              } else if (value == 'privacy') {
                _chooseAiDataSharing(forcePrompt: true);
              } else if (value == 'invoice') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const InvoiceGeneratorScreen(),
                  ),
                );
              } else if (value == 'statements') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const TransactionHistoryScreen(),
                  ),
                );
              } else if (value == 'reset') {
                _resetChat();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'voice',
                child: Row(
                  children: [
                    Icon(
                      _voiceRepliesEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      size: 18,
                      color: t.jade,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _voiceRepliesEnabled
                          ? 'Spoken replies: On'
                          : 'Spoken replies: Off',
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'privacy',
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 18, color: t.textMuted),
                    const SizedBox(width: 10),
                    Text(
                      'Privacy & account data',
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'invoice',
                child: Row(
                  children: [
                    Icon(Icons.request_quote_outlined,
                        size: 18, color: t.textMuted),
                    const SizedBox(width: 10),
                    Text(
                      'Create AI Invoice',
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'statements',
                child: Row(
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 18, color: t.textMuted),
                    const SizedBox(width: 10),
                    Text(
                      'Statements & History',
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 2),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: t.border.withValues(alpha: 0.45),
          ),
        ),
      ),
      body: TranzfaScaffoldBg(
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: _messages.isEmpty
                    ? _buildEmptyWorkspace(t, insight)
                    : _buildMessageList(t),
              ),
              _buildBottomComposerArea(t),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyWorkspace(TranzfaTokens t, AiInsightData insight) {
    final routeLabel = switch (insight.actionRoute) {
      'bills' => 'Open Bills',
      'invoice' => 'Create Invoice',
      'transactions' => 'View Activity',
      _ => 'Analyze Snapshot',
    };

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TranzfaGradientCard(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Center(
                        child: TranzfaMark(size: 24),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FINANCIAL COACH · SMART ASSISTANT',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFFA7F3D0),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Ask about Naira transfers, FX swaps, bills, invoices, or upload statements.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'How can I help with your banking?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 14),
              TranzfaSurfaceCard(
                radius: 18,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          insight.badge,
                          style: TextStyle(
                            color: t.jade,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const Spacer(),
                        if (insight.highlightValue.isNotEmpty)
                          Flexible(
                            child: Text(
                              insight.highlightValue,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.iconColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      insight.headline,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      insight.summary,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () =>
                                  _openInsightAction(insight.actionRoute),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 4,
                                ),
                                child: Text(
                                  routeLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          key: const Key('aiRefreshAnalysisBtn'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () async {
                            if (_includeAccountData != true) {
                              final allowed = await _chooseAiDataSharing(
                                forcePrompt: true,
                              );
                              if (!allowed || !mounted) return;
                            }
                            final bankService = Provider.of<BankingService>(
                              context,
                              listen: false,
                            );
                            final refreshed =
                                await AiService.getDashboardInsight(
                              bankService,
                              forceRefresh: true,
                            );
                            if (mounted) {
                              setState(() => _liveInsight = refreshed);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: t.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 13,
                                  color: t.textAccent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Analyze',
                                  style: TextStyle(
                                    color: t.textAccent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _sendMessage(
                            'Give me practical recommendations for: ${insight.headline}. ${insight.summary}',
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: t.jade.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Ask AI',
                                  style: TextStyle(
                                    color: t.jade,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 13,
                                  color: t.jade,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _buildStarterChip(
                    t: t,
                    icon: Iconsax.chart_2,
                    label: 'Monthly Naira budget',
                    onTap: () => _sendMessage(
                      'Help me build a realistic monthly Naira budget based on my current snapshot.',
                    ),
                  ),
                  _buildStarterChip(
                    t: t,
                    icon: Iconsax.flash_1,
                    label: 'Cut bill spend',
                    onTap: () => _sendMessage(
                      'How can I manage my airtime, data, and electricity spending more efficiently?',
                    ),
                  ),
                  _buildStarterChip(
                    t: t,
                    icon: Iconsax.shield_tick,
                    label: 'Transfer limits',
                    onTap: () => _sendMessage(
                      'Explain my current daily transfer limit and how KYC tiers affect it.',
                    ),
                  ),
                  _buildStarterChip(
                    t: t,
                    icon: Iconsax.document_text,
                    label: 'Attach receipt or PDF',
                    onTap: _openAttachmentSheet,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Tranzfa banking and app support only. Never share PINs, OTPs, or BVN.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.textMuted.withValues(alpha: 0.8),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStarterChip({
    required TranzfaTokens t,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: t.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: t.jade),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageList(TranzfaTokens t) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      itemCount: _messages.length + (_isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length && _isLoading) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(
              children: [
                SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.jade,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _loadingLabel,
                  style: TextStyle(color: t.textMuted, fontSize: 13.5),
                ),
              ],
            ),
          );
        }

        final msg = _messages[index];
        final isUser = msg['isUser'] == true;
        final msgId = msg['id']?.toString() ?? 'msg$index';
        final audioBytes = msg['audioBytes'] as Uint8List?;
        final hasAudio = audioBytes != null && audioBytes.isNotEmpty;
        final isVoiceNote = msg['isVoiceNote'] == true;
        final durationSec = msg['durationSeconds'] as int?;
        final mimeType = msg['mimeType']?.toString() ?? 'audio/mpeg';
        final cleanText =
            AiService.cleanReplyText(msg['text']?.toString() ?? '');
        final attachments = msg['attachments'] is List<AiChatAttachment>
            ? msg['attachments'] as List<AiChatAttachment>
            : const <AiChatAttachment>[];

        if (msg['isCard'] == true) {
          return _buildDynamicMessageCard(t, msg);
        }

        if (isUser) {
          return Align(
            alignment: Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.only(bottom: 16, left: 48),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: t.isDark
                    ? const Color(0xFF0D2D21)
                    : const Color(0xFFE3F1EC),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: t.isDark
                      ? const Color(0xFF174A36)
                      : const Color(0xFFC9E2D7),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (attachments.isNotEmpty) ...[
                    _buildBubbleAttachments(t, attachments, isUser: true),
                    const SizedBox(height: 8),
                  ],
                  if (isVoiceNote || hasAudio) ...[
                    _buildVoiceNoteBar(
                      t: t,
                      msgId: msgId,
                      isUser: true,
                      audioBytes: audioBytes,
                      durationSec: durationSec,
                      mimeType: mimeType,
                      textFallback: cleanText,
                    ),
                    const SizedBox(height: 8),
                  ],
                  SelectableText(
                    cleanText,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 14.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final isCopied = _copiedMessageId == msgId;
        return Padding(
          padding: const EdgeInsets.only(bottom: 20, right: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: t.jade.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: TranzfaSvgIcon('spark', size: 12, color: t.jade),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Tranzfa',
                    style: TextStyle(
                      color: t.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (isVoiceNote || hasAudio) ...[
                _buildVoiceNoteBar(
                  t: t,
                  msgId: msgId,
                  isUser: false,
                  audioBytes: audioBytes,
                  durationSec: durationSec,
                  mimeType: mimeType,
                  textFallback: cleanText,
                ),
                const SizedBox(height: 8),
              ],
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: t.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      cleanText,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 14.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          key: Key('aiListenMsg$index'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _toggleAudioPlayback(
                            msgId,
                            audioBytes,
                            textFallback: cleanText,
                            mimeType: mimeType,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_synthesizingMessageId == msgId)
                                  SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.8,
                                      color: t.jade,
                                    ),
                                  )
                                else
                                  Icon(
                                    (_playingMessageId == msgId &&
                                            _isPlayingAudio)
                                        ? Icons.pause_rounded
                                        : Icons.volume_up_rounded,
                                    size: 14,
                                    color: t.jade,
                                  ),
                                const SizedBox(width: 4),
                                Text(
                                  _synthesizingMessageId == msgId
                                      ? 'Preparing audio...'
                                      : ((_playingMessageId == msgId &&
                                              _isPlayingAudio)
                                          ? 'Pause'
                                          : 'Listen'),
                                  style: TextStyle(
                                    color: t.jade,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        InkWell(
                          key: Key('aiCopyMsg$index'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _copyMessage(msgId, cleanText),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isCopied
                                      ? Icons.check_rounded
                                      : Icons.copy_rounded,
                                  size: 13,
                                  color: t.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isCopied ? 'Copied' : 'Copy',
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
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
        );
      },
    );
  }

  Widget _buildBottomComposerArea(TranzfaTokens t) {
    final canSendText = _hasTypedText || _pendingAttachments.isNotEmpty;

    return Container(
      color: t.bg,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: _isRecording
          ? _buildRecordingBar(t)
          : Container(
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: t.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: t.isDark ? 0.25 : 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_pendingAttachments.isNotEmpty)
                    _buildPendingAttachmentsStrip(t),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                    child: TextField(
                      controller: _inputController,
                      minLines: 1,
                      maxLines: 5,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 15,
                        height: 1.4,
                      ),
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 6),
                        hintText: _pendingAttachments.isNotEmpty
                            ? 'Add a banking note about your file...'
                            : 'Ask about Tranzfa or banking...',
                        hintStyle: TextStyle(
                          color: t.textMuted,
                          fontSize: 15,
                        ),
                        border: InputBorder.none,
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                    child: Row(
                      children: [
                        InkWell(
                          key: const Key('aiAttachBtn'),
                          borderRadius: BorderRadius.circular(18),
                          onTap: _isLoading ? null : _openAttachmentSheet,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: _pendingAttachments.isNotEmpty
                                  ? t.jade.withValues(alpha: 0.16)
                                  : t.surface,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: TranzfaSvgIcon(
                                'plus',
                                size: 19,
                                color: _pendingAttachments.isNotEmpty
                                    ? t.jade
                                    : t.textMuted,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: _isLoading
                              ? null
                              : () => _pickAttachmentDirect('gallery'),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TranzfaSvgIcon(
                                  'photo',
                                  size: 14,
                                  color: t.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Photo',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: t.textMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: _isLoading
                              ? null
                              : () => _pickAttachmentDirect('document'),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TranzfaSvgIcon(
                                  'file',
                                  size: 14,
                                  color: t.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'PDF',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: t.textMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          key: const Key('aiVoiceMicBtn'),
                          borderRadius: BorderRadius.circular(18),
                          onTap: _isLoading ? null : _startVoiceRecording,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: t.surface,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: TranzfaSvgIcon(
                                'mic',
                                size: 18,
                                color: t.textMuted,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          key: const Key('aiTextSendBtn'),
                          onTap: (!_isLoading && canSendText)
                              ? () => _sendMessage(_inputController.text)
                              : null,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: (!_isLoading && canSendText)
                                  ? t.jade
                                  : t.surface,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: TranzfaSvgIcon(
                                'sendUp',
                                size: 18,
                                color: (!_isLoading && canSendText)
                                    ? Colors.white
                                    : t.textMuted.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildPendingAttachmentsStrip(TranzfaTokens t) {
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        itemCount: _pendingAttachments.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final att = _pendingAttachments[index];
          return Container(
            padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (att.isImage)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.memory(
                      att.bytes,
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          Icon(Iconsax.gallery, color: t.jade, size: 18),
                    ),
                  )
                else
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: t.jade.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(Iconsax.document_text, color: t.jade, size: 16),
                  ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        att.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        att.sizeLabel,
                        style: TextStyle(color: t.textMuted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                GestureDetector(
                  key: Key('removeAttachment$index'),
                  onTap: () {
                    setState(() => _pendingAttachments.removeAt(index));
                  },
                  child: Icon(Icons.close_rounded, size: 15, color: t.textMuted),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBubbleAttachments(
    TranzfaTokens t,
    List<AiChatAttachment> files, {
    required bool isUser,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: files.map((att) {
        if (att.isImage) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              att.bytes,
              width: 170,
              height: 116,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 140,
                height: 60,
                color: t.surface,
                alignment: Alignment.center,
                child: Text(
                  att.name,
                  style: TextStyle(color: t.textPrimary, fontSize: 11),
                ),
              ),
            ),
          );
        }
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: isUser
                ? Colors.black.withValues(alpha: t.isDark ? 0.25 : 0.06)
                : t.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: t.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Iconsax.document_text, size: 15, color: t.jade),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  '${att.name} (${att.sizeLabel})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRecordingBar(TranzfaTokens t) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: t.crimson.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Cancel',
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
            icon: Icon(Icons.close_rounded, color: t.textMuted, size: 20),
            onPressed: _cancelVoiceRecording,
          ),
          const SizedBox(width: 6),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: t.crimson,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Recording voice note · ${_formatDuration(_recordingSeconds)}',
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ),
          GestureDetector(
            key: const Key('aiVoiceSendBtn'),
            onTap: _stopAndSendVoiceNote,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: t.jade,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_upward_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceNoteBar({
    required TranzfaTokens t,
    required String msgId,
    required bool isUser,
    required Uint8List? audioBytes,
    required int? durationSec,
    required String mimeType,
    required String textFallback,
  }) {
    final isPlaying = _playingMessageId == msgId && _isPlayingAudio;
    final label = isUser
        ? (durationSec != null
            ? 'Voice note · ${_formatDuration(durationSec)}'
            : 'Voice note')
        : (isPlaying ? 'Playing voice reply' : 'Voice reply');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isUser
            ? Colors.black.withValues(alpha: t.isDark ? 0.22 : 0.05)
            : t.surface,
        borderRadius: BorderRadius.circular(14),
        border: isUser ? null : Border.all(color: t.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => _toggleAudioPlayback(
              msgId,
              audioBytes,
              textFallback: textFallback,
              mimeType: mimeType,
            ),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: t.jade, shape: BoxShape.circle),
              child: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [6, 12, 8, 14, 10, 13, 7, 11, 15, 9, 12, 6]
                      .map(
                        (h) => Container(
                          width: 3,
                          height: h.toDouble(),
                          margin: const EdgeInsets.only(right: 3),
                          decoration: BoxDecoration(
                            color: isPlaying
                                ? t.jade
                                : t.jade.withValues(alpha: 0.42),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDynamicMessageCard(
    TranzfaTokens t,
    Map<String, dynamic> msg,
  ) {
    final badge = msg['badge']?.toString() ?? 'WALLET PULSE';
    final title = msg['title']?.toString() ?? 'Account Insight';
    final summary = msg['summary']?.toString() ?? '';
    final route = msg['actionRoute']?.toString() ?? 'transactions';

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TranzfaSurfaceCard(
        radius: 18,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              badge,
              style: TextStyle(
                color: t.jade,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                summary,
                style: TextStyle(color: t.textMuted, fontSize: 13, height: 1.4),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ElevatedButton(
                onPressed: () => _openInsightAction(route),
                style: ElevatedButton.styleFrom(
                  backgroundColor: t.jade,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Text(
                  'Open Feature',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
