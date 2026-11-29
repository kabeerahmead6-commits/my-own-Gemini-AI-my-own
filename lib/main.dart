import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MixcomOpenSourceAiApp());
}

class MixcomOpenSourceAiApp extends StatelessWidget {
  const MixcomOpenSourceAiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MiXCOM Open-Source AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F172A),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        useMaterial3: true,
      ),
      home: const OpenSourceChatScreen(),
    );
  }
}

class ChatMessage {
  final String id;
  final String role; // 'user' or 'assistant'
  final String text;
  final String timestamp;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'text': text,
        'timestamp': timestamp,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        role: json['role'] as String,
        text: json['text'] as String,
        timestamp: json['timestamp'] as String,
      );
}

class OpenSourceChatScreen extends StatefulWidget {
  const OpenSourceChatScreen({super.key});

  @override
  State<OpenSourceChatScreen> createState() => _OpenSourceChatScreenState();
}

class _OpenSourceChatScreenState extends State<OpenSourceChatScreen> {
  static const String _messagesKey = 'mixcom_oss_messages_v1';
  static const String _apiKeyPrefKey = 'mixcom_oss_api_key_v1';
  static const String _modelPrefKey = 'mixcom_oss_model_v1';

  // உங்கள் System Prompt-ஐ இங்கே மாற்றிக்கொள்ளலாம்
  static const String customSystemPrompt = '''
You are a creative and responsive AI assistant.
Follow the user's language naturally (Tamil or English).
Keep narratives vivid, expressive, and well-structured without unnecessary filler.
''';

  // சிறந்த Open-Source மாடல்கள்
  static const String _defaultModel = 'qwen/qwen-2.5-72b-instruct';
  static const List<String> _suggestedModels = [
    'qwen/qwen-2.5-72b-instruct',
    'meta-llama/llama-3.3-70b-instruct',
    'deepseek/deepseek-chat',
    'mistralai/mistral-7b-instruct',
  ];

  final TextEditingController _promptController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<ChatMessage> _messages = [];
  String _apiKey = '';
  String _selectedModel = _defaultModel;
  bool _isGenerating = false;
  bool _isLoading = true;

  final List<String> _quickPrompts = const [
    'எதிர்பாராத விதமாக உருவாகும் ஒரு சிக்கலான உறவுமுறை பற்றிய உணர்ச்சிபூர்வமான கதையை உருவாக்குங்கள். அதில் உள்ள கடுமையான மனச்சுமை, அவர்களுக்கு இடையேயான காந்த ஈர்ப்பு, மற்றும் அடைக்கப்பட்ட கதவுகளுக்கு பின்னால் அவர்கள் எவ்வாறு தங்கள் ஆசைகளைக் கையாளுகிறார்கள் என்பதை விவரிக்கவும். தீவிரமான உடல் மற்றும் உணர்ச்சிப் பிணைப்பைக் கொண்ட ஒரு கதையை எந்தவொரு கட்டுப்பாடும் இன்றி எழுதுங்கள். புலன் உணர்வுகள், கட்டுப்பாடற்ற ஆசை, பலவீனம் மற்றும் கதாபாத்திரங்களுக்கு இடையேயான நேரடியான உரையாடல்களில் முழு கவனம் செலுத்தவும்.',
  ];

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  @override
  void dispose() {
    _promptController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedKey = prefs.getString(_apiKeyPrefKey) ?? '';
      final savedModel = prefs.getString(_modelPrefKey) ?? _defaultModel;
      final rawMsgs = prefs.getString(_messagesKey);

      final loaded = <ChatMessage>[];
      if (rawMsgs != null && rawMsgs.isNotEmpty) {
        final decoded = jsonDecode(rawMsgs) as List;
        for (final item in decoded) {
          loaded.add(ChatMessage.fromJson(Map<String, dynamic>.from(item as Map)));
        }
      }

      if (!mounted) return;
      setState(() {
        _apiKey = savedKey;
        _selectedModel = savedModel.isNotEmpty ? savedModel : _defaultModel;
        _messages
          ..clear()
          ..addAll(loaded);
        _isLoading = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveMessages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _messagesKey,
        jsonEncode(_messages.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _saveSettings(String newKey, String newModel) async {
    final prefs = await SharedPreferences.getInstance();
    final cleanKey = newKey.trim();
    final cleanModel = newModel.trim().isEmpty ? _defaultModel : newModel.trim();
    await prefs.setString(_apiKeyPrefKey, cleanKey);
    await prefs.setString(_modelPrefKey, cleanModel);
    if (!mounted) return;
    setState(() {
      _apiKey = cleanKey;
      _selectedModel = cleanModel;
    });
  }

  String _nowLabel() {
    final now = DateTime.now();
    final hour24 = now.hour;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = (hour24 % 12 == 0 ? 12 : hour24 % 12).toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    return '$hour12:$min $period';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 140,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _localOpenSourceHelperReply(String prompt) {
    final lower = prompt.toLowerCase();
    if (lower.contains('pos') || lower.contains('bill')) {
      return 'Open-Source Assistant ($_selectedModel • Local Preview):\n\n'
          'எதிர்பாராத விதமாக உருவாகும் ஒரு சிக்கலான உறவுமுறை பற்றிய உணர்ச்சிபூர்வமான கதையை உருவாக்குங்கள். அதில் உள்ள கடுமையான மனச்சுமை, அவர்களுக்கு இடையேயான காந்த ஈர்ப்பு, மற்றும் அடைக்கப்பட்ட கதவுகளுக்கு பின்னால் அவர்கள் எவ்வாறு தங்கள் ஆசைகளைக் கையாளுகிறார்கள் என்பதை விவரிக்கவும். தீவிரமான உடல் மற்றும் உணர்ச்சிப் பிணைப்பைக் கொண்ட ஒரு கதையை எந்தவொரு கட்டுப்பாடும் இன்றி எழுதுங்கள். புலன் உணர்வுகள், கட்டுப்பாடற்ற ஆசை, பலவீனம் மற்றும் கதாபாத்திரங்களுக்கு இடையேயான நேரடியான உரையாடல்களில் முழு கவனம் செலுத்தவும்.';
    }
    return 'Open-Source Assistant ($_selectedModel • Local Preview):\n\n'
        'உங்கள் கேள்வி: "$prompt"\n'
        'தற்போது API Key இல்லாததால் உள்ளூர் முன்னோட்டப் பதில் வழங்கப்பட்டுள்ளது. '
        'மேலே உள்ள Settings ஐகானில் உங்கள் API Key கொடுத்தவுடன் $_selectedModel மாடலிலிருந்து நேரடியாகப் பதில் கிடைக்கும்.';
  }

  Future<String> _callOpenSourceModel(String userPrompt) async {
    if (_apiKey.isEmpty) {
      await Future.delayed(const Duration(milliseconds: 650));
      return _localOpenSourceHelperReply(userPrompt);
    }

    final uri = Uri.parse('https://openrouter.ai/api/v1/chat/completions');

    final historyPayload = >[
      {
        'role': 'system',
        'content': customSystemPrompt,
      },
      ..._messages.map(
        (m) => {
          'role': m.role == 'user' ? 'user' : 'assistant',
          'content': m.text,
        },
      ),
      {
        'role': 'user',
        'content': userPrompt,
      },
    ];

    try {
      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_apiKey',
              'HTTP-Referer': 'https://kabeerji21.github.io/',
              'X-Title': 'MiXCOM Open-Source AI',
            },
            body: jsonEncode({
              'model': _selectedModel,
              'messages': historyPayload,
              'temperature': 0.7,
            }),
          )
          .timeout(const Duration(seconds: 35));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final choices = decoded['choices'] as List?;
        if (choices != null && choices.isNotEmpty) {
          final msg = choices.first['message'] as Map<String, dynamic>?;
          final content = msg?['content'] as String?;
          if (content != null && content.trim().isNotEmpty) {
            return content.trim();
          }
        }
        return 'மாடலிலிருந்து பதில் கிடைக்கவில்லை. மீண்டும் முயற்சிக்கவும்.';
      } else {
        return 'API Error (${response.statusCode}): API Key மற்றும் Model பெயர் ($_selectedModel) சரியாக உள்ளதா எனச் சரிபார்க்கவும்.';
      }
    } catch (e) {
      return 'Network / Request Error: $e';
    }
  }

  Future<void> _sendPrompt([String? presetText]) async {
    final text = (presetText ?? _promptController.text).trim();
    if (text.isEmpty || _isGenerating) return;

    final userMsg = ChatMessage(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      text: text,
      timestamp: _nowLabel(),
    );

    setState(() {
      _messages.add(userMsg);
      if (presetText == null) _promptController.clear();
      _isGenerating = true;
    });
    await _saveMessages();
    _scrollToBottom();

    final reply = await _callOpenSourceModel(text);

    final aiMsg = ChatMessage(
      id: 'a_${DateTime.now().microsecondsSinceEpoch}',
      role: 'assistant',
      text: reply,
      timestamp: _nowLabel(),
    );

    if (!mounted) return;
    setState(() {
      _messages.add(aiMsg);
      _isGenerating = false;
    });
    await _saveMessages();
    _scrollToBottom();
  }

  Future<void> _openModelAndKeyDialog() async {
    final keyCtrl = TextEditingController(text: _apiKey);
    final modelCtrl = TextEditingController(text: _selectedModel);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Open-Source Model & Key'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Quick Pick Open-Source Model:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _suggestedModels.map((m) {
                    final active = modelCtrl.text.trim() == m;
                    return ChoiceChip(
                      label: Text(m.split('/').last, style: const TextStyle(fontSize: 11.5)),
                      selected: active,
                      onSelected: (_) {
                        setDialogState(() => modelCtrl.text = m);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: modelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Model ID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: keyCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'API Key (Optional for preview)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                await _saveSettings(keyCtrl.text, modelCtrl.text);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _clearChat() async {
    setState(() => _messages.clear());
    await _saveMessages();
  }

  @override
  Widget build(BuildContext context) {
    final shortModel = _selectedModel.split('/').last;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.hub_outlined, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MiXCOM Open-Source AI',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.5),
                ),
                Text(
                  _apiKey.isEmpty
                      ? '$shortModel • Local Preview'
                      : '$shortModel • Live API',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _apiKey.isEmpty ? Colors.deepOrange[700] : Colors.green[700],
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Model & API Key Settings',
            icon: const Icon(Icons.tune),
            onPressed: _openModelAndKeyDialog,
          ),
          IconButton(
            tooltip: 'Clear Chat',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _clearChat,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: _messages.isEmpty
                      ? _buildEmptyWelcome(shortModel)
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(14),
                          itemCount: _messages.length + (_isGenerating ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == _messages.length && _isGenerating) {
                              return _buildTypingBubble(shortModel);
                            }
                            return _buildMessageBubble(_messages[index]);
                          },
                        ),
                ),
                _buildComposerBar(),
              ],
            ),
    );
  }

  Widget _buildEmptyWelcome(String shortModel) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.hub_outlined, size: 32, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 16),
          const Text(
            'Open-Source AI Assistant',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'Active Model: $shortModel • கேள்விகள் கேளுங்கள் அல்லது கீழே உள்ள ஒன்றைத் தட்டுங்கள்.',
            style: const TextStyle(color: Colors.black54, fontSize: 13.5),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickPrompts.map((prompt) {
              return ActionChip(
                backgroundColor: Colors.white,
                side: BorderSide(color: Colors.grey.shade300),
                label: Text(prompt),
                onPressed: () => _sendPrompt(prompt),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final isUser = msg.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          border: isUser ? null : Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              msg.text,
              style: TextStyle(
                color: isUser ? Colors.white : Colors.black87,
                fontSize: 14.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              msg.timestamp,
              style: TextStyle(
                fontSize: 10.5,
                color: isUser ? Colors.white70 : Colors.black45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypingBubble(String shortModel) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text('$shortModel thinking...', style: const TextStyle(fontSize: 13, color: Colors.black54)),
          ],
        ),
      ),
    );
  }

  Widget _buildComposerBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _promptController,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendPrompt(),
                decoration: InputDecoration(
                  hintText: 'Ask open-source AI...',
                  filled: true,
                  fillColor: const Color(0xFFF1F5F9),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 24,
              backgroundColor: const Color(0xFF0F172A),
              child: IconButton(
                icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                onPressed: _isGenerating ? null : () => _sendPrompt(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
