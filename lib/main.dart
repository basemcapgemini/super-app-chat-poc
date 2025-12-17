import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

void main() {
  runApp(const SuperAppChatPOC());
}

class SuperAppChatPOC extends StatelessWidget {
  const SuperAppChatPOC({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Digital Services Assistant',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF6F7FB),
      ),
      home: const ChatScreen(),
    );
  }
}

enum MsgRole { user, assistant }

class ChatMessage {
  final MsgRole role;
  final String text;

  /// Optional structured payload returned by backend (list of items).
  final List<Map<String, String>> payload;

  bool get hasPayload => payload.isNotEmpty;

  ChatMessage({
    required this.role,
    required this.text,
    this.payload = const [],
  });
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _uuid = const Uuid();
  late final String _sessionId;

  final _controller = TextEditingController();
  final _scrollCtrl = ScrollController();

  bool _sending = false;

  // POC: keep a local history
  final List<ChatMessage> _messages = [
    ChatMessage(
      role: MsgRole.assistant,
      text:
          "Hello 👋 I can help you with official services like complaints, certificates, and inquiries.",
    ),
    ChatMessage(
      role: MsgRole.assistant,
      text: "What would you like to do?\n"
          "• Create a complaint\n"
          "• Get a health certificate\n"
          "• View my reports",
    ),
  ];

  String get _chatUrl {
    // Android emulator uses 10.0.2.2 to reach host machine
    if (Platform.isAndroid) return "http://10.0.2.2:3000/chat";
    // iOS simulator can use localhost
    return "http://localhost:3000/chat";
  }

  @override
  void initState() {
    super.initState();
    _sessionId = "poc-${_uuid.v4()}";
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 300,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendText(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _messages.add(ChatMessage(role: MsgRole.user, text: trimmed));
    });
    _controller.clear();
    _scrollToBottom();

    try {
      final res = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          "Content-Type": "application/json",
          // Temporary token for complaint creation flow.
          "Authorization":
              "Bearer ZwEAAB+LCAAAAAAAAAoVj0tzgjAYAH9RHR7FjseKSUzaBA3JF+DiIGIFglofFfLrq9edPezWIztsSdUkDaPaUV809EqPMqpiOqXdOYOYzSb1yFjxAi168LYKuOoGsdDNd8ygCmCk7akBJDuJbWb6Gchg7RW6MNxIA5YJvpgHuRlSbiXRSjSgozDvb4z7wpQkSstQEsAF2WHAT1+DwkHqGKvh9EitgBR1fh74Hfg7Ii1THNkRvIIAwEX1s3SbHVwanpMdlhd9FJn0IgVW+5WVOLVnUfZDnAPImsglN+jVfc/7vElaFIqWB7ztBq74lfbw/hrnqgq50qFwTz4+mtJg7/k4CJc70dKIK+T264lBZPr2t4ndff5Lk8yvbqbcv+Hpx+q6XP18jY5+5tugXWwi/Q/6chTEZwEAAA==",
        },
        body: jsonEncode({
          "sessionId": _sessionId,
          "message": trimmed,
        }),
      );

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception("HTTP ${res.statusCode}: ${res.body}");
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final reply = (data["reply"] ?? "").toString();
      final payload = _normalizePayload(data["data"]);

      setState(() {
        _messages.add(ChatMessage(
          role: MsgRole.assistant,
          text: reply.isEmpty ? "…" : reply,
          payload: payload,
        ));
      });
      _scrollToBottom();
    } catch (e) {
      setState(() {
        _messages.add(ChatMessage(
          role: MsgRole.assistant,
          text: "⚠️ Failed to reach server.\n"
              "Make sure backend is running and URL is correct.\n"
              "Details: $e",
        ));
      });
      _scrollToBottom();
    } finally {
      setState(() => _sending = false);
    }
  }

  List<Map<String, String>> _normalizePayload(dynamic raw) {
    if (raw == null) return [];

    Map<String, String> _toStringMap(Map<dynamic, dynamic> map) {
      final result = <String, String>{};
      map.forEach((key, value) {
        final k = key?.toString() ?? "";
        if (k.isEmpty) return;
        if (value is Map || value is List) return;
        final v = value?.toString() ?? "";
        if (v.isEmpty) return;
        result[k] = v;
      });
      return result;
    }

    if (raw is List) {
      return raw
          .whereType<Map>()
          .map(_toStringMap)
          .where((m) => m.isNotEmpty)
          .toList();
    }
    if (raw is Map) {
      final single = _toStringMap(raw);
      return single.isEmpty ? [] : [single];
    }
    return [];
  }

  // UI helpers
  Widget _header() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2A4BFF), Color(0xFF3B2AE6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.shield_outlined, color: Colors.white),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Digital Services Assistant",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    "Official Government Services",
                    style: TextStyle(
                      color: Color(0xFFDCE3FF),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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

  Widget _bubble(ChatMessage m) {
    final isUser = m.role == MsgRole.user;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isUser ? const Color(0xFF2A4BFF) : Colors.white,
            borderRadius: BorderRadius.circular(16).copyWith(
              bottomRight: isUser ? const Radius.circular(6) : null,
              bottomLeft: !isUser ? const Radius.circular(6) : null,
            ),
            boxShadow: [
              if (!isUser)
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
            ],
          ),
          child: Column(
            crossAxisAlignment:
                isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                m.text,
                style: TextStyle(
                  color: isUser ? Colors.white : const Color(0xFF1F2A44),
                  fontSize: 14,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (!isUser && m.hasPayload) ...[
                const SizedBox(height: 10),
                _payloadCards(m.payload),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _payloadCards(List<Map<String, String>> payload) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: payload
          .asMap()
          .entries
          .map(
            (entry) => Container(
              margin:
                  EdgeInsets.only(bottom: entry.key == payload.length - 1 ? 0 : 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFEFF3FF), Color(0xFFE8F6FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD9E4FF)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: entry.value.entries
                    .map(
                      (kv) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF2A4BFF).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                kv.key,
                                style: const TextStyle(
                                  color: Color(0xFF2A4BFF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                kv.value,
                                style: const TextStyle(
                                  color: Color(0xFF1F2A44),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _quickActions() {
    final actions = const [
      "Create Complaint",
      "Health Certificate",
      "My Reports",
      "Business Inquiry",
    ];

    return SizedBox(
      height: 52,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        scrollDirection: Axis.horizontal,
        itemBuilder: (_, i) {
          return ActionChip(
            label: Text(actions[i]),
            onPressed: () => _sendText(actions[i]),
            backgroundColor: const Color(0xFFEAF0FF),
            labelStyle: const TextStyle(
              color: Color(0xFF2A4BFF),
              fontWeight: FontWeight.w700,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Color(0xFFCBD6FF)),
            ),
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemCount: actions.length,
      ),
    );
  }

  Widget _inputBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFE3E8F5)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (v) => _sendText(v),
                        decoration: const InputDecoration(
                          hintText: "Type your request…",
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        // POC: mic disabled (visual only)
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text("Mic is not enabled in this POC")),
                        );
                      },
                      icon: const Icon(Icons.mic_none),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 50,
              height: 50,
              child: FloatingActionButton(
                heroTag: "send",
                elevation: 0,
                backgroundColor: const Color(0xFF2A4BFF),
                onPressed: _sending ? null : () => _sendText(_controller.text),
                child: _sending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _header(),
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.only(top: 12, bottom: 6),
              itemCount: _messages.length,
              itemBuilder: (_, i) => _bubble(_messages[i]),
            ),
          ),
          _quickActions(),
          _inputBar(),
        ],
      ),
    );
  }
}
