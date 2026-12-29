import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:zime_hub_ui/hub_skins.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'core/app_auto_switch.dart';
import 'core/clipboard_history.dart';
import 'core/clipboard_sync_server.dart';
import 'core/console_settings.dart';
import 'core/desktop_shell.dart';
import 'core/windows_memory.dart';
import 'core/windows_mesh.dart';
import 'widgets/windows_dictation.dart';
import 'widgets/windows_rewrite.dart';
import 'core/dictionary_repository.dart';
import 'core/mac_dictionary_service.dart';
import 'widgets/mac_about.dart';
import 'widgets/mac_models.dart';
import 'core/file_picker.dart';
import 'core/lan_peer_sync_client.dart';
import 'core/lan_sync_qr.dart';
import 'core/learned_words.dart';
import 'core/localsend_client.dart';
import 'widgets/peer_radar.dart';
import 'core/native_bridge.dart';
import 'core/native_preferences.dart';
import 'core/schema_repository.dart';
import 'core/sync_inspector.dart';
import 'core/typing_extras.dart';
import 'core/typing_stats_model.dart';
import 'core/webdav_sync.dart';
import 'core/windows_ocr.dart';
import 'core/zime_control_client.dart';
import 'core/zime_paths.dart';
import 'core/zime_rust_ffi.dart';
import 'dictionary/dictionary_settings_page.dart';
import 'widgets/app_switch_picker_dialog.dart';
import 'widgets/rheinmetall_dropdown.dart';
import 'widgets/rheinmetall_keyboard_heatmap.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final userDir = ZimePaths.userDataDir;
  final settings = ConsoleSettings.load(userDir);
  final native = NativePreferences();
  if (native.isSupported) {
    settings.applyNativePreferences(
      native.readAllSync(ConsoleSettings.nativeSyncKeys),
    );
  }
  runApp(ZimeControlCenterApp(initialSettings: settings));
}

class ZimeControlCenterApp extends StatefulWidget {
  final ConsoleSettings? initialSettings;
  final bool autoStartLocalSend;

  const ZimeControlCenterApp({
    super.key,
    this.initialSettings,
    this.autoStartLocalSend = true,
  });

  @override
  State<ZimeControlCenterApp> createState() => _ZimeControlCenterAppState();
}

class _ZimeControlCenterAppState extends State<ZimeControlCenterApp> {
  late ConsoleSettings _settings;
  late ThemeMode _themeMode;
  bool get _supportsSkins => Platform.isMacOS || Platform.isWindows;
  final _skins = SkinLibrary(ZimePaths.userDataDir);
  ZimeSkin? _skin;

  @override
  void initState() {
    super.initState();
    _settings =
        widget.initialSettings ?? ConsoleSettings.load(ZimePaths.userDataDir);
    if (_supportsSkins) _skin = _skins.restore();
    _themeMode = _parseThemeMode(_settings.themeMode);
  }

  static ThemeMode _parseThemeMode(String mode) => switch (mode) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => ThemeMode.system,
  };

  void _cycleTheme() {
    setState(() {
      _themeMode = switch (_themeMode) {
        ThemeMode.system => ThemeMode.dark,
        ThemeMode.dark => ThemeMode.light,
        ThemeMode.light => ThemeMode.system,
      };
      _settings.themeMode = switch (_themeMode) {
        ThemeMode.system => 'system',
        ThemeMode.dark => 'dark',
        ThemeMode.light => 'light',
      };
      _settings.save(ZimePaths.userDataDir);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZIME 跨端控制中心',
      debugShowCheckedModeBanner: false,
      themeMode: _skin == null ? _themeMode : ThemeMode.dark,
      theme: buildRheinmetallTheme(Brightness.light),
      darkTheme: _skin?.theme() ?? buildRheinmetallTheme(Brightness.dark),
      home: ControlCenterShell(
        settings: _settings,
        themeMode: _skin == null ? _themeMode : ThemeMode.dark,
        skin: _skin,
        onAppearance: _supportsSkins
            ? (context) => showDialog<void>(
                context: context,
                builder: (_) => ZimeSkinPicker(
                  library: _skins,
                  linkCandidates: Platform.isMacOS || Platform.isWindows,
                  openFolder: ZimeNativeBridge.openPath,
                  active: _skin,
                  onApply: (skin) {
                    setState(() => _skin = skin);
                    if (Platform.isWindows) {
                      unawaited(ZimeNativeBridge.notifyPreferencesChanged());
                    }
                  },
                  cycle: _cycleTheme,
                ),
              )
            : null,
        onCycleTheme: _cycleTheme,
        autoStartLocalSend: widget.autoStartLocalSend,
      ),
    );
  }
}

class ControlCenterShell extends StatefulWidget {
  final ConsoleSettings settings;
  final ThemeMode themeMode;
  final VoidCallback onCycleTheme;
  final ZimeSkin? skin;
  final void Function(BuildContext)? onAppearance;
  final bool autoStartLocalSend;

  const ControlCenterShell({
    super.key,
    required this.settings,
    required this.themeMode,
    required this.onCycleTheme,
    this.skin,
    this.onAppearance,
    this.autoStartLocalSend = true,
  });

  @override
  State<ControlCenterShell> createState() => _ControlCenterShellState();
}

class _ControlCenterShellState extends State<ControlCenterShell> {
  int _selectedIndex = 0;
  final _rust = ZimeRustCore.instance;
  void _showAppearance() {
    final action = widget.onAppearance;
    if (action == null) {
      widget.onCycleTheme();
    } else {
      action(context);
    }
  }

  late final String _userDir = ZimePaths.userDataDir;
  ZimeControlClient? _zimeControl;
  late LocalSendHubClient _localSend;
  ClipboardSyncServer? _clipboardServer;
  LanPeerSyncClient? _lanPeerClient;
  WindowsRewrite get _rewriteService=>WindowsRewrite(_aiUrlCtrl.text.trim(),_aiKeyCtrl.text.trim(),_aiModelCtrl.text.trim(),_aiPolishStyle);
  late final _windowsHost=WindowsMesh(_userDir,widget.settings.syncDeviceId,
    ()=>widget.settings.syncDeviceName,changed:(){
      _clipboardServer?.resetSubscriptions();
      if(mounted)setState(()=>_updateWindowsHost(true));
    });

  void _updateWindowsHost(bool changed){
    final host=_windowsHost;
    _meshOwner=host.owner==host.host?'':host.owner;
    _meshGrants=host.ids;
    _meshPaused=host.paused;
    _meshMuted=host.muted;
    _meshOnline=_clipboardServer?.isRunning==true?host.online:{};
    if(changed||host.ids.isNotEmpty){
      _syncFollowers=host.members.map(SyncFollowerInfo.fromMap).whereType<SyncFollowerInfo>().toList();
      _syncLastHubName=_syncFollowers.where((f)=>f.id==host.owner).firstOrNull?.name??'';
      _syncRole=_meshOwner.isEmpty?'hub':'follower';
      if(changed){
        widget.settings.syncDeviceRole=_syncRole;
        widget.settings.save(_userDir);
      }
    }
  }
  late final _windowsMemory = WindowsMemory(_userDir);
  Timer? _voiceTimer;
  bool _shortcutAvailable = false;
  Future<void> _configureVoiceShortcut() async {
    if (!Platform.isWindows || Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    final enabled =
        _onlineAsrEnabled &&
        !_voiceOnDeviceOnly &&
        _asrKeyCtrl.text.trim().isNotEmpty;
    final registered = await DesktopShell.channel.invokeMethod<bool>(
      'voiceShortcut',
      enabled,
    );
    if (mounted) setState(() => _shortcutAvailable = registered == true);
  }

  ValueNotifier<bool>? _stopVoice;

  Future<void> _exchangeVoice() async {
    try {
      await _lanPeerClient?.exchangeMemory();
    } catch (_) {
      // Retry on the next tick. Local learning survives an offline peer.
    }
  }

  Future<void> _dictate(bool target) async {
    if (_stopVoice != null) {
      _stopVoice!.value = !_stopVoice!.value;
      return;
    }
    if (!_onlineAsrEnabled ||
        _voiceOnDeviceOnly ||
        _asrKeyCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请开启在线语音、填写密钥并关闭强制本地离线识别')));
      return;
    }
    final stop = _stopVoice = ValueNotifier(false);
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => WindowsDictation(
          memory: _windowsMemory,
          polish:_aiPolishEnabled?_rewriteService:null,
          url: _asrUrlCtrl.text.trim().replaceFirst(RegExp(r'/+$'), ''),
          apiKey: _asrKeyCtrl.text.trim(),
          model: _asrModelCtrl.text.trim(),
          target: target,
          stop: stop,
          onLearn: () => unawaited(_exchangeVoice()),
        ),
      );
    } finally {
      _stopVoice = null;
      await DesktopShell.channel.invokeMethod<void>('voiceFinished');
    }
  }

  Widget _windowsMeshCard(LanPeerSyncClient client) {
    final mesh = client.mesh;
    final owner = mesh['owner'] == client.myDeviceId;
    final members = owner
        ? (mesh['members'] as List).cast<Map>()
        : <Map>[
            {'name': client.peerName, 'id': client.peerDeviceId},
          ];
    final paused = mesh['paused'] as List? ?? [];
    final muted = mesh['muted'] as List? ?? [];
    Future<void> action(String op, String id) async {
      try {
        await client.meshAction(op, id);
        if (!mounted || client != _lanPeerClient) return;
        if (op == 'leave' || client.mesh['removed'] == true) {
          _disconnectPairedLanPeer();
        }
      } catch (_) {
        if (op=='leave'&&mounted&&!client.isOnline&&client==_lanPeerClient){
          _disconnectPairedLanPeer();
          return;
        }
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('操作失败，请检查连接和节点权限')));
        }
      }
    }

    return RheinmetallCard(
      title: '根服务器与从节点',
      code: 'MODULE // AUTHORITY',
      trailing: RheinmetallStatusTag(
        label: mesh.isEmpty
            ? '连接中'
            : owner
            ? '主节点'
            : '从节点',
      ),
      children: [
        Text(
          '${client.myDeviceId} · ${client.statusText}',
          style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
        ),
        const SizedBox(height: 10),
        if (!owner && mesh.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              '正在核对授权。旧版共享配对已停用，若授权已被撤销，请断开后重新配对。',
              style: TextStyle(fontSize: 12),
            ),
          ),
        MeshTopology(
          nodes: [
            for (final m in members)
              (
                name: m['name'].toString(),
                mobile:
                    m['platform'] == 'Android' || m['platform'] == 'android',
                link: client.paused || paused.contains(m['id'])
                    ? MeshLink.paused
                    : !client.isOnline ||
                          (m['lastSeen'] is int &&
                              DateTime.now().millisecondsSinceEpoch -
                                      m['lastSeen'] >
                                  90000)
                    ? MeshLink.offline
                    : client.muted || muted.contains(m['id'])
                    ? MeshLink.muted
                    : MeshLink.direct,
              ),
          ],
          actionFor: owner
              ? (i) => MeshMemberMenu(
                  id: members[i]['id'],
                  name: members[i]['name'],
                  paused: paused.contains(members[i]['id']),
                  host: members[i]['id'] == mesh['host'],
                  command: action,
                )
              : null,
        ),
        if (!owner && mesh.isNotEmpty)
          MeshSelfActions(
            paused: client.paused,
            muted: client.muted,
            command: action,
          ),
      ],
    );
  }
  String _clipboardServerStatus = '';
  bool _pairingInProgress = false;
  String _outgoingPairCode = '';
  String _outgoingPairTarget = '';
  String _lanPairFeedback = '';
  bool _lanPairFeedbackOk = true;
  bool _showFallbackQr = false;
  bool _showNearbyDiscovery = false;
  late final DesktopShell _desktopShell = DesktopShell();
  bool _startupEnabled = false;
  bool? _hubMenuBarOnly;
  bool _hubDisplayChanging = false;
  String _desktopFeedback = '';

  late StatsBundle _statsBundle;
  late final MacDictionaryService _dictionaryService = MacDictionaryService(
    userDir: _userDir,
  );
  List<ZimePhrase> _phrases = [];
  late DictionaryCatalog _dicts;
  late SyncOverview _sync;
  late String _generatedPairingCode;

  int _scanGeneration = 0;
  List<DiscoveredLocalSendPeer> _peers = [];
  String _localSendFeedback = '';
  String _receivedText = '';
  String _aiPreviewStyle = 'smooth';

  bool _autoCopyReceivedText = true;
  String? _statsFilterPath;

  String _phraseQuery = '';
  String _phraseMessage = '';
  bool _phraseMessageIsError = false;

  String _dictMessage = '';
  bool _dictMessageIsError = false;
  final _dictImportPathCtrl = TextEditingController();

  bool _autoAcceptText = true;
  String _settingsFeedback = '';

  final _codeCtrl = TextEditingController();
  final _textCtrl = TextEditingController();
  final _sendTextCtrl = TextEditingController();
  final _sendFileCtrl = TextEditingController();
  final _phraseSearchCtrl = TextEditingController();
  final _aliasCtrl = TextEditingController();
  final _downloadDirCtrl = TextEditingController();
  final _clipboardPortCtrl = TextEditingController();
  final _learnedSearchCtrl = TextEditingController();
  final _asrUrlCtrl = TextEditingController();
  final _asrKeyCtrl = TextEditingController();
  final _asrModelCtrl = TextEditingController();
  final _aiUrlCtrl = TextEditingController();
  final _aiKeyCtrl = TextEditingController();
  final _aiModelCtrl = TextEditingController();

  final _native = NativePreferences();
  Map<String, dynamic> _nativePrefs = const {};

  List<RimeSchemaOption> _schemas = [];
  String _activeSchemaId = 'rime_ice';
  List<LearnedWordEntry> _learnedWords = [];
  String _learnedQuery = '';
  String _backupMessage = '';
  bool _backupMessageIsError = false;
  bool _backupBusy = false;
  String _deployMessage = '';

  bool _clipboardSyncEnabled = false;
  int _clipboardSyncPort = 18740;
  bool _clipboardAllowSend = true;
  bool _clipboardAllowReceive = true;
  String _clipboardLanIP = '127.0.0.1';
  String get _activePairingCode {
    final saved = widget.settings.syncPairingCode.trim();
    return saved.isEmpty ? _generatedPairingCode : saved;
  }

  ClipboardHistoryStore? _clipboardHistory;
  ClipboardHistoryMonitor? _clipboardHistoryMonitor;
  bool _clipboardHistoryEnabled = false;
  int _clipboardHistoryMaxCount = clipboardHistoryDefaultMaxCount;
  int _clipboardHistoryKeepDays = clipboardHistoryDefaultKeepDays;
  String _clipboardHistoryMessage = '';
  bool _localSendNativeEnabled = true;
  bool _localSendNativeAutoAccept = true;

  String _voiceHoldKey = 'rightOption';
  bool _voiceHoldAutoCommit = true;
  bool _onlineAsrEnabled = false;
  bool _aiPolishEnabled = false;
  String _aiPolishStyle = 'smooth';
  String _voiceLocale = 'zh-CN';
  bool _voiceOnDeviceOnly = true;
  bool _ocrCopyToClipboard = true;
  bool _ocrAutoInsert = true;
  bool _ocrRunning = false;

  final _webdavUrlCtrl = TextEditingController();
  final _webdavUserCtrl = TextEditingController();
  final _webdavPasswordCtrl = TextEditingController();
  final _webdavFolderCtrl = TextEditingController();
  final _webdavPassCtrl = TextEditingController();
  final _syncDeviceNameCtrl = TextEditingController();
  String _syncRole = 'hub';
  bool _syncRoleEdited = false;
  String _syncLastHubName = '';
  String _syncAsrCompatibility = '';
  bool _syncKicked = false;
  Set<String> _meshGrants = {}, _meshPaused = {}, _meshMuted = {}, _meshOnline = {};
  String _meshOwner = '';
  String _meshSnapshot = '';
  int _syncRoleChangedAt = 0;
  List<SyncFollowerInfo> _syncFollowers = const [];
  List<String> _syncKickedDevices = const [];
  Timer? _syncStatusTimer;
  bool _webdavEnabled = false;
  bool _syncBusy = false;
  String _syncFeedback = '';
  bool _syncFeedbackOk = true;
  int _syncConfigRevision = 0;

  String _nativeOrientation = 'horizontal';
  String _nativeTheme = 'glass';
  double _nativeFontSize = 15.0;
  bool _nativeShowPreedit = true;
  bool _nativeChinesePunctuation = true;
  bool _nativeTraditional = false;
  bool _nativeNeighbor = false;
  bool _nativeCnEnAutoSpace = true;
  bool _nativeDatetimeCandidates = true;
  bool _nativeCalculator = true;
  bool _nativePairedSymbols = false;
  List<String> _nativeFuzzyGroups = const [];
  bool _nativeFuzzyDoublePinyin = true;
  bool _nativeShiftAscii = true;
  String _nativeCommentMode = 'auto';
  String _nativePreeditPosition = 'inline';
  bool _appSwitchEnabled = false;
  List<AppSwitchRule> _appSwitchRules = const [];
  String _appSwitchFeedback = '';
  String _nativeFeedback = '';

  static const _asrPresets = <({String name, String url, String model})>[
    (
      name: '硅基流动',
      url: 'https://api.siliconflow.cn/v1',
      model: 'FunAudioLLM/SenseVoiceSmall',
    ),
    (
      name: '千问 Omni',
      url: 'https://cn-beijing.maas.qianwenaiapi.com/compatible-mode/v1',
      model: 'qwen3.5-omni-flash',
    ),
    (
      name: '阿里实时 (Qwen3流式)',
      url: 'wss://dashscope.aliyuncs.com/api-ws/v1/realtime',
      model: 'qwen3-asr-flash-realtime',
    ),
    (
      name: '阿里实时 (Paraformer流式)',
      url: 'wss://dashscope.aliyuncs.com/api-ws/v1/inference',
      model: 'paraformer-realtime-v2',
    ),
    (
      name: 'Groq',
      url: 'https://api.groq.com/openai/v1',
      model: 'whisper-large-v3-turbo',
    ),
    (name: 'OpenAI', url: 'https://api.openai.com/v1', model: 'whisper-1'),
    (
      name: '小米 MiMo',
      url: 'https://api.xiaomimimo.com/v1',
      model: 'mimo-v2.5-asr',
    ),
    (name: 'DeepSeek', url: 'https://api.deepseek.com/v1/tools/asr', model: ''),
  ];

  static const _llmPresets = <({String name, String url, String model})>[
    (
      name: 'DeepSeek',
      url: 'https://api.deepseek.com/v1',
      model: 'deepseek-chat',
    ),
    (
      name: '阿里百炼',
      url: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
      model: 'qwen-turbo',
    ),
    (
      name: '硅基流动',
      url: 'https://api.siliconflow.cn/v1',
      model: 'Qwen/Qwen2.5-7B-Instruct',
    ),
    (
      name: '豆包（火山方舟）',
      url: 'https://ark.cn-beijing.volces.com/api/v3',
      model: 'doubao-1-5-lite-32k-250115',
    ),
    (name: 'OpenAI', url: 'https://api.openai.com/v1', model: 'gpt-4o-mini'),
  ];

  static const _nativePrefKeys = [
    ...ConsoleSettings.nativeSyncKeys,
    'zime.rime.activeSchemaId',
    'zime.candidate.orientation',
    'zime.candidate.theme',
    'zime.candidate.fontSize',
    'zime.candidate.showPreedit',
    'zime.typing.chinesePunctuation',
    'zime.typing.traditionalOutput',
    'zime.typing.neighborCorrection',
    cnEnAutoSpaceKey,
    datetimeCandidatesKey,
    calculatorKey,
    pairedSymbolsKey,
    fuzzyPinyinKey,
    fuzzyDoublePinyinKey,
    'zime.behavior.shiftToggleAscii',
    'zime.candidate.comments',
    'zime.candidate.preeditPosition',
    appSwitchEnabledKey,
    appSwitchRulesKey,
    'zime.sync.enabled',
    'zime.sync.port',
    'zime.sync.allowSend',
    'zime.sync.allowReceive',
    'zime.sync.configRevision',
    'zime.localsend.enabled',
    'zime.localsend.autoAccept',
    'zime.multimodal.voiceHoldKey',
    'zime.multimodal.voiceHoldAutoCommit',
    'zime.multimodal.voiceLocale',
    'zime.multimodal.voiceOnDeviceOnly',
    'zime.multimodal.ocrCopyToClipboard',
    'zime.multimodal.ocrAutoInsert',
    clipboardHistoryEnabledKey,
    clipboardHistoryMaxCountKey,
    clipboardHistoryKeepDaysKey,
    'zime.ai.onlineAsrEnabled',
    'zime.ai.onlineAsrBaseURL',
    'zime.ai.onlineAsrApiKey',
    'zime.ai.onlineAsrModel',
    'zime.ai.polishEnabled',
    'zime.ai.apiBaseURL',
    'zime.ai.apiKey',
    'zime.ai.model',
    'zime.ai.polishStyle',
  ];

  StreamSubscription<List<DiscoveredLocalSendPeer>>? _peerSub;
  StreamSubscription<void>? _changeSub;
  StreamSubscription<String>? _receiveSub;

  @override
  void initState() {
    super.initState();
    if (_native.isSupported) {
      _nativePrefs = _native.readAllSync(_nativePrefKeys);
      if (_nativePrefs.isNotEmpty) {
        widget.settings.applyNativePreferences(_nativePrefs);
      }
    }
    _initNativeUiValues();
    _initClipboardHistory();
    _autoAcceptText = widget.settings.autoAcceptText;
    _autoCopyReceivedText = widget.settings.autoCopyReceivedText;
    _aliasCtrl.text = widget.settings.localSendAlias;
    _downloadDirCtrl.text = widget.settings.downloadDir;
    _webdavUrlCtrl.text = widget.settings.webdavUrl;
    _webdavUserCtrl.text = widget.settings.webdavUser;
    _webdavPasswordCtrl.text = widget.settings.webdavPassword;
    _webdavFolderCtrl.text = widget.settings.webdavFolder;
    _webdavPassCtrl.text = widget.settings.webdavPassphrase;
    _webdavEnabled = widget.settings.webdavEnabled;
    _syncRole = widget.settings.syncDeviceRole;
    _syncConfigRevision = _readNativeInt('zime.sync.configRevision', 0);
    _generatedPairingCode = widget.settings.syncPairingCode.trim().isNotEmpty
        ? widget.settings.syncPairingCode.trim()
        : _rust.generatePairingCode(length: 24);
    _ensureSyncIdentity();
    _syncDeviceNameCtrl.text = widget.settings.syncDeviceName;
    _zimeControl = Platform.isMacOS
        ? ZimeControlClient(userDir: _userDir)
        : null;
    _loadData();
    if(Platform.isWindows){
      _updateWindowsHost(false);
      _syncStatusTimer=Timer.periodic(const Duration(seconds:4),(_){
        if(mounted&&_meshGrants.isNotEmpty)setState(()=>_updateWindowsHost(false));
      });
    }
    _initLocalSend();
    _refreshLanIP();
    if (!Platform.isMacOS) unawaited(_applyClipboardSyncServer());
    _restorePairedLanPeer();
    if(Platform.isWindows){
      DesktopShell.channel.setMethodCallHandler((call)async{
        if(call.method=='voice'&&mounted)unawaited(_dictate(call.arguments==true));
      });
      unawaited(_configureVoiceShortcut());
      _voiceTimer=Timer.periodic(const Duration(seconds:60),(_)=>unawaited(_exchangeVoice()));
    }
    if (_zimeControl != null &&
        !Platform.environment.containsKey('FLUTTER_TEST')) {
      unawaited(_refreshNativeSyncStatus());
      _syncStatusTimer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => unawaited(_refreshNativeSyncStatus()),
      );
    }
    unawaited(_loadStartupState());
    if (Platform.isMacOS) unawaited(_loadHubDisplayMode());
  }

  Future<void> _loadStartupState() async {
    final enabled = await _desktopShell.isStartupEnabled();
    if (mounted && enabled != _startupEnabled) {
      setState(() => _startupEnabled = enabled);
    }
  }

  Future<void> _loadHubDisplayMode() async {
    final enabled = await _desktopShell.menuBarOnly();
    if (mounted) setState(() => _hubMenuBarOnly = enabled);
  }

  Future<void> _setHubDisplayMode(bool value) async {
    setState(() => _hubDisplayChanging = true);
    final ok = await _desktopShell.setMenuBarOnly(value);
    if (!mounted) return;
    setState(() {
      _hubDisplayChanging = false;
      if (ok) _hubMenuBarOnly = value;
      _desktopFeedback = ok ? '' : 'Hub 显示位置切换失败';
    });
  }

  Future<void> _setStartupEnabled(bool value) async {
    final ok = await _desktopShell.setStartupEnabled(value);
    if (!mounted) return;
    setState(() {
      if (ok) _startupEnabled = value;
      _desktopFeedback = ok
          ? (value ? '已启用开机自动启动' : '已关闭开机自动启动')
          : '开机启动设置失败，请检查系统权限或启动项文件';
    });
  }

  Future<void> _showHubWindow() async {
    final ok = await _desktopShell.showWindow();
    if (!mounted) return;
    setState(() {
      _desktopFeedback = ok ? '已显示 Hub 窗口' : '当前平台桌面外壳尚未提供窗口动作';
    });
  }

  void _initClipboardHistory() {
    final store = ClipboardHistoryStore(
      filePath: ZimePaths.clipboardHistoryFile,
      maxEntries: _clipboardHistoryMaxCount,
      keepDays: _clipboardHistoryKeepDays,
    )..load();
    _clipboardHistory = store;
    _clipboardHistoryMonitor = ClipboardHistoryMonitor(
      readClipboard: _readSystemClipboard,
      store: store,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
    _refreshClipboardHistoryMonitor();
  }

  Future<String?> _readSystemClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  }

  void _refreshClipboardHistoryMonitor() {
    final monitor = _clipboardHistoryMonitor;
    if (monitor == null) return;
    if (_clipboardHistoryEnabled) {
      monitor.start();
    } else {
      monitor.stop();
    }
  }

  void _saveClipboardHistorySettings() {
    final store = _clipboardHistory;
    if (store != null) {
      store.maxEntries = _clipboardHistoryMaxCount;
      store.keepDays = _clipboardHistoryKeepDays;
      store.applyLimits();
    }
    final results = <bool>[
      _native.writeBool(clipboardHistoryEnabledKey, _clipboardHistoryEnabled),
      _native.writeInt(clipboardHistoryMaxCountKey, _clipboardHistoryMaxCount),
      _native.writeInt(clipboardHistoryKeepDaysKey, _clipboardHistoryKeepDays),
    ];
    _refreshClipboardHistoryMonitor();
    if (!mounted) return;
    setState(() {
      _clipboardHistoryMessage = _native.isSupported && results.any((ok) => ok)
          ? '已保存剪贴板历史设置（${_clipboardHistoryEnabled ? '后台记录中' : '已暂停记录'}）'
          : '已在本机生效';
    });
  }

  void _toggleClipboardHistoryPin(String id) {
    final changed = _clipboardHistory?.togglePin(id) ?? false;
    if (!changed || !mounted) return;
    setState(() {
      _clipboardHistoryMessage = '';
    });
  }

  void _removeClipboardHistoryEntry(String id) {
    final changed = _clipboardHistory?.remove(id) ?? false;
    if (!changed || !mounted) return;
    setState(() {
      _clipboardHistoryMessage = '';
    });
  }

  void _clearClipboardHistoryUnpinned() {
    final changed = _clipboardHistory?.clearUnpinned() ?? false;
    if (!mounted) return;
    setState(() {
      _clipboardHistoryMessage = changed ? '已清理未固定记录' : '没有可清理的未固定记录';
    });
  }

  Future<void> _copyClipboardHistoryEntry(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) setState(() => _clipboardHistoryMessage = '已复制到剪贴板');
    } catch (_) {
      if (mounted) setState(() => _clipboardHistoryMessage = '写入剪贴板失败');
    }
  }

  String _formatClipboardHistoryTime(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _applyNativeSyncConfig() async {
    if (!Platform.isMacOS) return;
    await ZimeNativeBridge.notifyPreferencesChanged();
    final control = _zimeControl;
    if (control == null) return;
    try {
      await control.request('sync.reload', timeout: const Duration(seconds: 6));
    } catch (_) {}
  }

  Future<void> _applyClipboardSyncServer() async {
    if (Platform.isMacOS) return;
    final enabled = _clipboardSyncEnabled &&
        !(Platform.isWindows && widget.settings.pairedLanPeerCode.startsWith('zm2-'));
    final port = _clipboardSyncPort;
    final code = widget.settings.syncPairingCode.trim();
    final existing = _clipboardServer;
    if (!enabled) {
      _clipboardServer = null;
      if (existing != null) await existing.stop();
      if (mounted && _clipboardServerStatus != '未启用') {
        setState(() => _clipboardServerStatus = '未启用');
      }
      return;
    }
    if (code.length < 16) {
      if (mounted) {
        setState(() => _clipboardServerStatus = '配对码未生成或过短');
      }
      return;
    }
    if (existing != null &&
        existing.isRunning &&
        existing.boundPort == port &&
        existing.config.pairingCode == code) {
      existing.updateConfig(
        ClipboardSyncConfig(
          port: port,
          pairingCode: code,
          allowSend: _clipboardAllowSend,
          allowReceive: _clipboardAllowReceive,
        ),
      );
      return;
    }
    _clipboardServer = null;
    if (existing != null) await existing.stop();
    final server = ClipboardSyncServer(
      mesh:Platform.isWindows?_windowsHost:null,
      memory:Platform.isWindows?_windowsMemory:null,
      store: _HubClipboardStore(),
      config: ClipboardSyncConfig(
        port: port,
        pairingCode: code,
        allowSend: _clipboardAllowSend,
        allowReceive: _clipboardAllowReceive,
      ),
      onUserDbSync: (incoming) async {
        final remoteDevId = (incoming['device_id'] ?? '').toString().trim();
        if (remoteDevId.isNotEmpty) {
          _recordNetworkedPeerId(remoteDevId);
        }
        final localIsHub = Platform.isWindows
            ? _windowsHost.owner == _windowsHost.host
            : _syncRole == 'hub';
        final merged = LanPeerSyncClient.mergeRemoteUserDbPayload(
          userDir: _userDir,
          rust: _rust,
          myDeviceId: widget.settings.syncDeviceId,
          incoming: incoming,
          nativePrefs: _native,
          localIsHub: localIsHub,
        );
        if (merged.phrasesAdded > 0) {
          unawaited(ZimeNativeBridge.redeployRime());
        }
        if (mounted) {
          setState(() {
            _loadData();
            if (merged.aiConfigUpdated) {
              _refreshMultimodalUiFromNativePrefs();
            }
          });
        }
        if (merged.aiConfigUpdated) {
          if (Platform.isWindows) {
            unawaited(_configureVoiceShortcut());
          } else if (Platform.isMacOS) {
            unawaited(_applyNativeSyncConfig());
          }
        }
        final response = LanPeerSyncClient.buildLocalUserDbPayload(
          userDir: _userDir,
          rust: _rust,
          deviceId: widget.settings.syncDeviceId,
          deviceName: widget.settings.syncDeviceName.trim().isNotEmpty
              ? widget.settings.syncDeviceName.trim()
              : widget.settings.localSendAlias,
          platform: Platform.isWindows ? 'windows' : Platform.operatingSystem,
          isHub: localIsHub,
          nativePrefs: _native,
        );
        if(Platform.isWindows){
          final wire=incoming['voice_memory'];
          final view=await _windowsMemory.request(wire is String && wire.isNotEmpty?
            {'op':'merge','wire':wire}:{'op':'status'});
          if(view['enabled']==true)response['voice_memory']=view['wire'];
        }
        return (200, response);
      },
      rust: _rust,
    );
    try {
      final bound = await server.start();
      if (!mounted ||
          !_clipboardSyncEnabled ||
          _clipboardSyncPort != port ||
          widget.settings.syncPairingCode.trim() != code) {
        await server.stop();
        return;
      }
      _clipboardServer = server;
      setState(() => _clipboardServerStatus = '监听中（端口 $bound）');
    } catch (e) {
      await server.stop();
      if (mounted) {
        setState(() => _clipboardServerStatus = '启动失败：$e');
      }
    }
  }

  Future<void> _refreshLanIP() async {
    final ip = await ZimeNativeBridge.localLanIPv4();
    if (mounted && ip != _clipboardLanIP) {
      setState(() => _clipboardLanIP = ip);
    }
  }

  String get _prefsStoreName => Platform.isMacOS ? 'macOS 原生偏好' : '本机配置文件';

  String get _prefsTargetDesc => Platform.isMacOS
      ? 'macOS 原生偏好（${_native.domain}）'
      : '本机配置文件（${_native.storagePath}）';

  String get _notifyNativeSuffix => (Platform.isMacOS || Platform.isWindows) ? '，并通知 ZIME 即时应用' : '';

  String _readNativeString(String key, String fallback) {
    final v = _nativePrefs[key];
    return v is String ? v : fallback;
  }

  bool _readNativeBool(String key, bool fallback) {
    final v = _nativePrefs[key];
    if (v is bool) return v;
    if (v is num) return v != 0;
    return fallback;
  }

  double _readNativeDouble(String key, double fallback) {
    final v = _nativePrefs[key];
    if (v is num) return v.toDouble();
    return fallback;
  }

  int _readNativeInt(String key, int fallback) {
    final v = _nativePrefs[key];
    if (v is num) return v.toInt();
    return fallback;
  }

  void _initNativeUiValues() {
    _activeSchemaId = _readNativeString('zime.rime.activeSchemaId', 'rime_ice');
    _nativeOrientation = _readNativeString(
      'zime.candidate.orientation',
      'horizontal',
    );
    _nativeTheme = _readNativeString('zime.candidate.theme', 'glass');
    _nativeFontSize = _readNativeDouble(
      'zime.candidate.fontSize',
      15.0,
    ).clamp(12.0, 24.0).toDouble();
    _nativeShowPreedit = _readNativeBool('zime.candidate.showPreedit', true);
    _nativeChinesePunctuation = _readNativeBool(
      'zime.typing.chinesePunctuation',
      true,
    );
    _nativeTraditional = _readNativeBool(
      'zime.typing.traditionalOutput',
      false,
    );
    _nativeNeighbor = _readNativeBool('zime.typing.neighborCorrection', false);
    _nativeCnEnAutoSpace = _readNativeBool(cnEnAutoSpaceKey, true);
    _nativeDatetimeCandidates = _readNativeBool(datetimeCandidatesKey, true);
    _nativeCalculator = _readNativeBool(calculatorKey, true);
    _nativePairedSymbols = _readNativeBool(pairedSymbolsKey, false);
    _nativeFuzzyGroups = decodeFuzzyPinyinGroupIds(
      _nativePrefs[fuzzyPinyinKey],
    );
    _nativeFuzzyDoublePinyin = _readNativeBool(fuzzyDoublePinyinKey, true);
    _nativeShiftAscii = _readNativeBool('zime.behavior.shiftToggleAscii', true);
    _nativeCommentMode = _readNativeString('zime.candidate.comments', 'auto');
    _nativePreeditPosition = _readNativeString(
      'zime.candidate.preeditPosition',
      'inline',
    );
    _appSwitchEnabled = _readNativeBool(appSwitchEnabledKey, false);
    _appSwitchRules = decodeAppSwitchRules(_nativePrefs[appSwitchRulesKey]);
    _appSwitchFeedback = '';
    _clipboardSyncEnabled = _readNativeBool('zime.sync.enabled', false) ||
        (!Platform.isWindows&&widget.settings.knownNetworkedPeerIds.isNotEmpty);
    final port = _readNativeInt('zime.sync.port', 18740);
    _clipboardSyncPort = (port >= 1024 && port <= 65535) ? port : 18740;
    _clipboardPortCtrl.text = _clipboardSyncPort.toString();
    _clipboardAllowSend = _readNativeBool('zime.sync.allowSend', true);
    _clipboardAllowReceive = _readNativeBool('zime.sync.allowReceive', true);
    _clipboardHistoryEnabled = _readNativeBool(
      clipboardHistoryEnabledKey,
      false,
    );
    final historyLimit = _readNativeInt(
      clipboardHistoryMaxCountKey,
      clipboardHistoryDefaultMaxCount,
    );
    _clipboardHistoryMaxCount =
        clipboardHistoryCountOptions.contains(historyLimit)
        ? historyLimit
        : clipboardHistoryDefaultMaxCount;
    final historyDays = _readNativeInt(
      clipboardHistoryKeepDaysKey,
      clipboardHistoryDefaultKeepDays,
    );
    _clipboardHistoryKeepDays = clipboardHistoryDayOptions.contains(historyDays)
        ? historyDays
        : clipboardHistoryDefaultKeepDays;
    _clipboardHistory
      ?..maxEntries = _clipboardHistoryMaxCount
      ..keepDays = _clipboardHistoryKeepDays
      ..applyLimits();
    _refreshClipboardHistoryMonitor();
    _localSendNativeEnabled = _readNativeBool('zime.localsend.enabled', true);
    _localSendNativeAutoAccept = _readNativeBool(
      'zime.localsend.autoAccept',
      true,
    );
    _voiceHoldKey = _readNativeString(
      'zime.multimodal.voiceHoldKey',
      'rightOption',
    );
    _voiceHoldAutoCommit = _readNativeBool(
      'zime.multimodal.voiceHoldAutoCommit',
      true,
    );
    _voiceLocale = _readNativeString('zime.multimodal.voiceLocale', 'zh-CN');
    _voiceOnDeviceOnly = _readNativeBool(
      'zime.multimodal.voiceOnDeviceOnly',
      true,
    );
    _ocrCopyToClipboard = _readNativeBool(
      'zime.multimodal.ocrCopyToClipboard',
      true,
    );
    _ocrAutoInsert = _readNativeBool('zime.multimodal.ocrAutoInsert', true);
    _onlineAsrEnabled = _readNativeBool('zime.ai.onlineAsrEnabled', false);
    _asrUrlCtrl.text = _readNativeString(
      'zime.ai.onlineAsrBaseURL',
      'https://api.siliconflow.cn/v1',
    );
    _asrKeyCtrl.text = _readNativeString('zime.ai.onlineAsrApiKey', '');
    _asrModelCtrl.text = _readNativeString(
      'zime.ai.onlineAsrModel',
      'FunAudioLLM/SenseVoiceSmall',
    );
    _aiPolishEnabled = _readNativeBool('zime.ai.polishEnabled', false);
    _aiUrlCtrl.text = _readNativeString(
      'zime.ai.apiBaseURL',
      'https://api.deepseek.com/v1',
    );
    _aiKeyCtrl.text = _readNativeString('zime.ai.apiKey', '');
    _aiModelCtrl.text = _readNativeString('zime.ai.model', 'deepseek-chat');
    _aiPolishStyle = _readNativeString('zime.ai.polishStyle', 'smooth');
    _schemas = loadRimeSchemas(
      sharedDataDir: ZimePaths.resolveSharedDataDir(),
      userDataDir: _userDir,
    );
    _learnedWords = loadLearnedWords(_userDir);
  }

  void _refreshMultimodalUiFromNativePrefs() {
    if (!_native.isSupported) return;
    _nativePrefs = _native.readAllSync(_nativePrefKeys);
    _voiceOnDeviceOnly = _readNativeBool(
      'zime.multimodal.voiceOnDeviceOnly',
      true,
    );
    _onlineAsrEnabled = _readNativeBool('zime.ai.onlineAsrEnabled', false);
    _asrUrlCtrl.text = _readNativeString(
      'zime.ai.onlineAsrBaseURL',
      'https://api.siliconflow.cn/v1',
    );
    _asrKeyCtrl.text = _readNativeString('zime.ai.onlineAsrApiKey', '');
    _asrModelCtrl.text = _readNativeString(
      'zime.ai.onlineAsrModel',
      'FunAudioLLM/SenseVoiceSmall',
    );
    _aiPolishEnabled = _readNativeBool('zime.ai.polishEnabled', false);
    _aiUrlCtrl.text = _readNativeString(
      'zime.ai.apiBaseURL',
      'https://api.deepseek.com/v1',
    );
    _aiKeyCtrl.text = _readNativeString('zime.ai.apiKey', '');
    _aiModelCtrl.text = _readNativeString('zime.ai.model', 'deepseek-chat');
    _aiPolishStyle = _readNativeString('zime.ai.polishStyle', 'smooth');
  }

  void _ensureSyncIdentity() {
    var changed = false;
    if (widget.settings.syncDeviceId.trim().isEmpty) {
      final prefix = Platform.isMacOS
          ? 'mac'
          : Platform.isWindows
          ? 'win'
          : Platform.isAndroid
          ? 'android'
          : 'linux';
      final raw = _rust.generatePairingCode(length: 8).toLowerCase();
      final clean = raw.replaceAll(RegExp(r'[^a-z0-9]'), '');
      widget.settings.syncDeviceId =
          '$prefix-${clean.padRight(8, '0').substring(0, 8)}';
      changed = true;
    }
    if (widget.settings.syncDeviceName.trim().isEmpty) {
      widget.settings.syncDeviceName = Platform.localHostname;
      changed = true;
    }
    if (widget.settings.syncPairingCode.trim().isEmpty) {
      widget.settings.syncPairingCode = _generatedPairingCode;
      changed = true;
    }
    if (changed) widget.settings.save(_userDir);
  }

  void _initLocalSend() {
    _localSend = LocalSendHubClient(
      alias: widget.settings.localSendAlias,
      downloadDir: widget.settings.downloadDir,
      autoAcceptText: _autoAcceptText,
      acceptIncoming: true,
      remoteControl: _zimeControl,
      zimeSyncInfoProvider: () => ZimeSyncHostInfo(
        deviceId: widget.settings.syncDeviceId,
        deviceName: widget.settings.syncDeviceName.trim().isNotEmpty
            ? widget.settings.syncDeviceName.trim()
            : widget.settings.localSendAlias,
        syncPort: _clipboardSyncPort,
        syncEnabled: _clipboardSyncEnabled,
        role: _syncRole,
        pairingCode: Platform.isWindows ? '' : _activePairingCode,
        hasMesh: _hasActiveMesh(),
      ),
      issueGrant:Platform.isWindows?(req){
        if(_lanPeerClient!=null||_clipboardServer?.isRunning!=true)return null;
        try{return _windowsHost.issue(req.fromDeviceId,req.fromAlias,req.fromPlatform);}
        catch(_){return null;}
      }:null,
      onEnsureSyncServerEnabled: () async {
        if (!_clipboardSyncEnabled) {
          _clipboardSyncEnabled = true;
          _native.writeBool('zime.sync.enabled', true);
          _native.writeInt('zime.sync.port', _clipboardSyncPort);
          _native.writeString('zime.sync.pairingCode', _activePairingCode);
          if (mounted) setState(() {});
        }
        await _applyClipboardSyncServer();
      },
      onAdoptMeshPairingCode: (newCode) => _adoptMeshPairingCode(newCode),
    );
    _peerSub = _localSend.peersStream.listen((list) {
      if (mounted) setState(() => _peers = list);
      _updatePairedLanPeerIpFromDiscovery(list);
    });
    _changeSub = _localSend.changesStream.listen((_) {
      if (mounted) setState(() {});
    });
    _receiveSub = _localSend.receivedStream.listen((text) async {
      if (mounted) setState(() => _receivedText = text);
      if (_autoCopyReceivedText) {
        try {
          await Clipboard.setData(ClipboardData(text: text));
          if (mounted) {
            setState(() => _localSendFeedback = '已收到文本并自动写入系统剪贴板');
          }
        } catch (_) {}
      }
    });
    if (!widget.autoStartLocalSend) return;
    if (_localSend.isRemoteMode) {
      unawaited(_localSend.refreshRemote());
    } else {
      unawaited(_localSend.start());
    }
  }

  Future<void> _recreateLocalSend() async {
    await _peerSub?.cancel();
    await _changeSub?.cancel();
    await _receiveSub?.cancel();
    await _localSend.dispose();
    if (!mounted) return;
    _peers = [];
    _receivedText = '';
    _initLocalSend();
    if (_zimeControl != null) {
      await _localSend.refreshRemote();
    } else {
      await _localSend.start();
    }
  }

  void _loadData() {
    _statsBundle = loadStatsBundle(_userDir);
    _phrases = _rust.loadPhrases(_userDir);
    final sharedDir = ZimePaths.resolveSharedDataDir();
    _dicts = loadDictionaryCatalog(_userDir, sharedDataDir: sharedDir);
    _schemas = loadRimeSchemas(sharedDataDir: sharedDir, userDataDir: _userDir);
    _learnedWords = loadLearnedWords(_userDir);
    _sync = inspectSyncWorkspace(_userDir);
  }

  void _reloadData() {
    setState(_loadData);
  }

  void _restorePairedLanPeer() {
    if (!widget.autoStartLocalSend) return;
    final url = widget.settings.pairedLanPeerUrl.trim();
    final code = widget.settings.pairedLanPeerCode.trim();
    if (url.isEmpty || code.length < 16) return;
    if(Platform.isWindows&&!code.startsWith('zm2-')){
      _lanPairFeedbackOk=false;
      _lanPairFeedback='已升级为独立授权，请重新扫描并配对。原有词库保留。';
      return;
    }
    _startLanPeerClient(
      peerId: widget.settings.pairedLanPeerId,
      peerName: widget.settings.pairedLanPeerName.isNotEmpty
          ? widget.settings.pairedLanPeerName
          : url,
      peerUrl: url,
      pairingCode: code,
      peerPlatform: widget.settings.pairedLanPeerPlatform,
    );
  }

  void _startLanPeerClient({
    required String peerId,
    required String peerName,
    required String peerUrl,
    required String pairingCode,
    required String peerPlatform,
  }) {
    _lanPeerClient?.stop(notify: false);
    final client = LanPeerSyncClient(
      memory:Platform.isWindows?_windowsMemory:null,
      clipboard: _HubClipboardStore(),
      rust: _rust,
      userDir: _userDir,
      myDeviceId: widget.settings.syncDeviceId,
      myDeviceName: widget.settings.syncDeviceName.trim().isNotEmpty
          ? widget.settings.syncDeviceName.trim()
          : widget.settings.localSendAlias,
      myPlatform: Platform.isMacOS
          ? 'macos'
          : Platform.isWindows
              ? 'windows'
              : Platform.operatingSystem,
      isHubProvider: () => _syncRole == 'hub',
      nativePrefs: _native,
      autoSyncUserDbOnConnect: true,
      peerDeviceId: peerId,
      peerName: peerName,
      peerUrl: peerUrl,
      pairingCode: pairingCode,
      peerPlatform: peerPlatform,
      onStatusChanged: () {
        if (mounted) {
          setState(() {
            final peer = _lanPeerClient;
            if (Platform.isWindows &&
                peer != null &&
                peer.managed &&
                peer.mesh.isNotEmpty) {
              final role =
                  peer.mesh['owner'] == peer.myDeviceId ? 'hub' : 'follower';
              if (_syncRole != role) {
                _syncRole = role;
                widget.settings.syncDeviceRole = role;
                widget.settings.save(_userDir);
              }
            }
          });
        }
      },
      onDataMerged: () {
        if (mounted) {
          setState(() {
            _loadData();
            _refreshMultimodalUiFromNativePrefs();
          });
        }
        if (Platform.isWindows) {
          unawaited(_configureVoiceShortcut());
        } else if (Platform.isMacOS) {
          unawaited(_applyNativeSyncConfig());
        }
      },
    );
    _lanPeerClient = client;
    client.start();
    if(Platform.isWindows && client.managed)unawaited(_applyClipboardSyncServer());
  }

  String get _myMeshId => Platform.isMacOS || Platform.isWindows ? '' : computeZimeMeshId(_activePairingCode);

  bool _hasActiveMesh() =>
      _lanPeerClient != null ||
      widget.settings.pairedLanPeerId.trim().isNotEmpty ||
      widget.settings.knownNetworkedPeerIds.isNotEmpty ||
      _syncFollowers.isNotEmpty;

  Future<void> _adoptMeshPairingCode(String newCode) async {
    final trimmed = newCode.trim();
    if (trimmed.length < 16 || trimmed.startsWith('zm2-') || _lanPeerClient?.managed==true) return;
    if (widget.settings.syncPairingCode.trim() == trimmed &&
        _generatedPairingCode == trimmed) {
      return;
    }
    widget.settings.syncPairingCode = trimmed;
    _generatedPairingCode = trimmed;
    widget.settings.save(_userDir);
    if (_native.isSupported) {
      _native.writeString('zime.sync.pairingCode', trimmed);
      _native.writeBool('zime.sync.enabled', true);
      _native.writeInt('zime.sync.port', _clipboardSyncPort);
    }
    if (!_clipboardSyncEnabled) {
      _clipboardSyncEnabled = true;
    }
    if (Platform.isMacOS) {
      await _applyNativeSyncConfig();
    } else {
      await _applyClipboardSyncServer();
    }
    if (_lanPeerClient != null) {
      _lanPeerClient!.pairingCode = trimmed;
    }
    if (mounted) setState(() {});
    unawaited(_localSend.scanNearby());
  }

  void _updatePairedLanPeerIpFromDiscovery(List<DiscoveredLocalSendPeer> list) {
    final myMesh = _myMeshId;
    final targetId = widget.settings.pairedLanPeerId.trim();
    DiscoveredLocalSendPeer? autoConnectCandidate;
    for (final peer in list) {
      final zs = peer.zimeSync;
      if (zs == null) continue;
      final sameMesh = myMesh.isNotEmpty && zs.meshId.isNotEmpty && zs.meshId == myMesh;
      if (sameMesh) {
        _recordNetworkedPeerId(zs.deviceId);
        if (peer.isZimeSyncHost && zs.deviceId != widget.settings.syncDeviceId) {
          autoConnectCandidate ??= peer;
        }
      }
      if (targetId.isNotEmpty && zs.deviceId == targetId && zs.syncPort > 0) {
        final nextUrl = 'http://${peer.ip}:${zs.syncPort}';
        if (nextUrl != widget.settings.pairedLanPeerUrl) {
          widget.settings.pairedLanPeerUrl = nextUrl;
          widget.settings.pairedLanPeerName = peer.alias;
          widget.settings.save(_userDir);
          _lanPeerClient?.updateEndpoint(nextUrl, newName: peer.alias);
        }
      }
    }
    // Transitive auto-mesh: if A-B and A-C share the same meshId, B and C auto-link without pairing!
    if (_lanPeerClient?.managed!=true && autoConnectCandidate != null &&
        widget.autoStartLocalSend &&
        _activePairingCode.length >= 16) {
      final client = _lanPeerClient;
      final shouldAutoLink = client == null ||
          (!client.isOnline &&
              autoConnectCandidate.zimeSync!.deviceId != targetId);
      if (shouldAutoLink) {
        final zs = autoConnectCandidate.zimeSync!;
        final url = 'http://${autoConnectCandidate.ip}:${zs.syncPort}';
        final code = _activePairingCode;
        widget.settings
          ..pairedLanPeerId = zs.deviceId
          ..pairedLanPeerName = autoConnectCandidate.alias
          ..pairedLanPeerUrl = url
          ..pairedLanPeerCode = code
          ..pairedLanPeerPlatform = autoConnectCandidate.deviceModel;
        widget.settings.save(_userDir);
        _startLanPeerClient(
          peerId: zs.deviceId,
          peerName: autoConnectCandidate.alias,
          peerUrl: url,
          pairingCode: code,
          peerPlatform: autoConnectCandidate.deviceModel,
        );
        if (mounted) {
          setState(() {
            _lanPairFeedbackOk = true;
            _lanPairFeedback =
                '同网自动组网：已免配对直连「${autoConnectCandidate!.alias}」';
          });
        }
      }
    }
  }

  Future<void> _startZeroQrPairing(DiscoveredLocalSendPeer peer) async {
    if (_pairingInProgress) return;
    if(Platform.isWindows&&(_meshGrants.isNotEmpty||_lanPeerClient!=null)){
      setState((){_lanPairFeedback='已有组网，请先退出当前 Mesh，或在本机批准其他设备加入。';_lanPairFeedbackOk=false;});
      return;
    }
    final hadMeshBefore = _hasActiveMesh();
    setState(() {
      _pairingInProgress = true;
      _outgoingPairCode = '';
      _outgoingPairTarget = peer.alias;
      _lanPairFeedback = '正在向「${peer.alias}」发起免扫码配对…';
      _lanPairFeedbackOk = true;
    });
    try {
      final grant = await _localSend.requestZimePairing(
        peer,
        myDeviceId: widget.settings.syncDeviceId,
        myAlias: widget.settings.localSendAlias,
        myPlatform: Platform.isMacOS
            ? 'macos'
            : Platform.isWindows
                ? 'windows'
                : Platform.operatingSystem,
        mySyncPort: _clipboardSyncPort,
        onCodeGenerated: (code) {
          if (mounted) {
            setState(() {
              _outgoingPairCode = code;
              _lanPairFeedback = '请在「${peer.alias}」上核对确认码并点击「同意配对」';
            });
          }
        },
      );
      if(Platform.isWindows&&!grant.pairingCode.startsWith('zm2-'))throw StateError('请先升级对方的独立授权服务');
      var effectiveCode = grant.pairingCode;
      // Never adopt an individual grant as the local server's shared secret.
      final individual = grant.pairingCode.startsWith('zm2-');
      if (!individual && hadMeshBefore && !grant.hasMesh && _activePairingCode.length >= 16) {
        final adopted = await _localSend.adoptPeerMeshKey(
          peer,
          currentPairingCode: grant.pairingCode,
          newPairingCode: _activePairingCode,
        );
        if (adopted) {
          effectiveCode = _activePairingCode;
        } else {
          await _adoptMeshPairingCode(grant.pairingCode);
        }
      } else if (!individual) {
        await _adoptMeshPairingCode(grant.pairingCode);
      }
      _recordNetworkedPeerId(grant.deviceId);
      widget.settings
        ..pairedLanPeerId = grant.deviceId
        ..pairedLanPeerName = grant.deviceName
        ..pairedLanPeerUrl = grant.serverUrl
        ..pairedLanPeerCode = effectiveCode
        ..pairedLanPeerPlatform = grant.platform;
      widget.settings.save(_userDir);
      _startLanPeerClient(
        peerId: grant.deviceId,
        peerName: grant.deviceName,
        peerUrl: grant.serverUrl,
        pairingCode: effectiveCode,
        peerPlatform: grant.platform,
      );
      if (mounted) {
        setState(() {
          _pairingInProgress = false;
          _outgoingPairCode = '';
          _lanPairFeedbackOk = true;
          _lanPairFeedback = '已免扫码配对「${grant.deviceName}」并统一组网密钥，同网设备将自动互联';
        });
      }
      unawaited(_syncPairedLanPeerNow());
    } catch (e) {
      if (mounted) {
        setState(() {
          _pairingInProgress = false;
          _outgoingPairCode = '';
          _lanPairFeedbackOk = false;
          _lanPairFeedback = '$e'.replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _syncPairedLanPeerNow() async {
    final client = _lanPeerClient;
    if (client == null) return;
    try {
      final msg = await client.syncUserDataNow();
      if (mounted) {
        setState(() {
          _lanPairFeedbackOk = true;
          _lanPairFeedback = msg;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _lanPairFeedbackOk = false;
          _lanPairFeedback = '同步失败：${'$e'.replaceFirst('Exception: ', '')}';
        });
      }
    }
  }

  void _recordNetworkedPeerId(String deviceId) {
    final id = deviceId.trim();
    if (id.isEmpty || id == widget.settings.syncDeviceId) return;
    if (!widget.settings.knownNetworkedPeerIds.contains(id)) {
      widget.settings.knownNetworkedPeerIds.add(id);
      widget.settings.save(_userDir);
    }
  }

  bool _isPeerAlreadyNetworked(DiscoveredLocalSendPeer peer) {
    if (Platform.isWindows) {
      return _meshGrants.contains(peer.zimeSync?.deviceId) ||
          (_lanPeerClient != null &&
              peer.zimeSync?.deviceId == _lanPeerClient!.peerDeviceId);
    }
    if (Platform.isMacOS && peer.deviceType == 'mobile') {
      return _meshGrants.contains(peer.zimeSync?.deviceId);
    }
    final peerMesh = peer.zimeSync?.meshId.trim() ?? '';
    final myMesh = _myMeshId;
    if (peerMesh.isNotEmpty && myMesh.isNotEmpty && peerMesh == myMesh) {
      return true;
    }
    final peerId = peer.zimeSync?.deviceId.trim() ?? '';
    if (peerId.isNotEmpty) {
      if (peerId == widget.settings.pairedLanPeerId.trim()) return true;
      if (widget.settings.knownNetworkedPeerIds.contains(peerId)) return true;
      if (_syncFollowers.any((f) => f.id == peerId)) return true;
    }
    final client = _lanPeerClient;
    if (client != null) {
      final host = Uri.tryParse(client.peerUrl)?.host ?? '';
      if (host.isNotEmpty && host == peer.ip) return true;
    }
    return false;
  }

  void _disconnectPairedLanPeer() {
    final oldId = widget.settings.pairedLanPeerId.trim();
    _lanPeerClient?.stop(notify: false);
    _lanPeerClient = null;
    if(Platform.isWindows){
      _syncRole='hub';
      widget.settings.syncDeviceRole=_syncRole;
    }
    if (oldId.isNotEmpty) {
      widget.settings.knownNetworkedPeerIds.remove(oldId);
    }
    widget.settings
      ..pairedLanPeerId = ''
      ..pairedLanPeerName = ''
      ..pairedLanPeerUrl = ''
      ..pairedLanPeerCode = ''
      ..pairedLanPeerPlatform = '';
    widget.settings.save(_userDir);
    if(Platform.isWindows)unawaited(_applyClipboardSyncServer());
    setState(() {
      _lanPairFeedbackOk = true;
      _lanPairFeedback = '已断开与对端电脑的局域网直连配对';
    });
  }

  @override
  void dispose() {
    _voiceTimer?.cancel();
    if(Platform.isWindows) DesktopShell.channel.setMethodCallHandler(null);
    _syncStatusTimer?.cancel();
    _lanPeerClient?.stop(notify: false);
    _lanPeerClient = null;
    final clipboardServer = _clipboardServer;
    _clipboardServer = null;
    if (clipboardServer != null) unawaited(clipboardServer.stop());
    _clipboardHistoryMonitor?.stop();
    _localSend.dispose();
    _codeCtrl.dispose();
    _textCtrl.dispose();
    _sendTextCtrl.dispose();
    _sendFileCtrl.dispose();
    _phraseSearchCtrl.dispose();
    _aliasCtrl.dispose();
    _downloadDirCtrl.dispose();
    _clipboardPortCtrl.dispose();
    _learnedSearchCtrl.dispose();
    _asrUrlCtrl.dispose();
    _asrKeyCtrl.dispose();
    _asrModelCtrl.dispose();
    _aiUrlCtrl.dispose();
    _aiKeyCtrl.dispose();
    _aiModelCtrl.dispose();
    _dictImportPathCtrl.dispose();
    _webdavUrlCtrl.dispose();
    _webdavUserCtrl.dispose();
    _webdavPasswordCtrl.dispose();
    _webdavFolderCtrl.dispose();
    _webdavPassCtrl.dispose();
    _syncDeviceNameCtrl.dispose();
    super.dispose();
  }

  static final _destinations = [
    (
      label: '输入统计',
      icon: Icons.bar_chart_rounded,
      code: '01',
      tag: 'TELEMETRY',
      subtitle: '跨端输入统计与键盘遥测',
    ),
    (
      label: '短语与词库',
      icon: Icons.menu_book_rounded,
      code: '02',
      tag: 'LEXICON',
      subtitle: '自定义短语、细胞词库与个人记忆',
    ),
    (
      label: 'LocalSend 快传',
      icon: Icons.send_rounded,
      code: '03',
      tag: 'TRANSFER',
      subtitle: '局域网文本与文件快传',
    ),
    (
      label: '跨端同步',
      icon: Icons.sync_rounded,
      code: '04',
      tag: 'SYNC',
      subtitle: 'WebDAV 配置与设备同步',
    ),
    (
      label: '控制台设置',
      icon: Icons.tune_rounded,
      code: '05',
      tag: 'CONFIG',
      subtitle: '输入法、外观与多模态参数',
    ),
    (
      label: (Platform.isMacOS || Platform.isWindows) ? '核心诊断' : '核心与关于',
      icon: Icons.memory_rounded,
      code: '06',
      tag: 'DIAGNOSTICS',
      subtitle: 'Rust 核心、架构与运行诊断',
    ),
    if (Platform.isMacOS || Platform.isWindows)
      (
        label: '本地模型',
        icon: Icons.memory_rounded,
        code: '07',
        tag: 'MODELS',
        subtitle: Platform.isMacOS
            ? '听写、词库与实际使用记录'
            : '输入引擎、已编译词库与在线服务',
      ),
    if (Platform.isMacOS || Platform.isWindows)
      (
        label: '关于 ZIME',
        icon: Icons.info_outline_rounded,
        code: '08',
        tag: 'ABOUT',
        subtitle: Platform.isMacOS ? 'Mac 版信息与更新记录' : 'Windows 版信息与更新记录',
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final wide = MediaQuery.of(context).size.width >= 760;

    final body = IndexedStack(
      index: _selectedIndex,
      children: [
        _buildStatsTab(cs),
        _buildPhrasesTab(cs),
        _buildLocalSendTab(cs),
        _buildSyncTab(cs),
        _buildSettingsTab(cs),
        _buildAboutTab(cs),
        if (Platform.isMacOS || Platform.isWindows)
          _selectedIndex == 6 ? const MacModels() : const SizedBox.shrink(),
        if (Platform.isMacOS || Platform.isWindows) const MacAbout(),
      ],
    );

    if (wide) {
      final desktopBody = RheinmetallBackdrop(
        child: Row(
          children: [
            _buildDesktopSidebar(cs, tokens),
            Expanded(
              child: Column(
                children: [
                  _buildDesktopTopbar(cs, tokens),
                  _buildIncomingPairingBanner(cs, tokens),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1480),
                        child: body,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
      return Scaffold(
        body: Platform.isMacOS
            ? Column(
                children: [
                  _buildWindowTitlebar(tokens),
                  Expanded(child: desktopBody),
                ],
              )
            : desktopBody,
      );
    }

    final current = _destinations[_selectedIndex];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const RheinmetallLogoMark(size: 23),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current.label,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: tokens.chassisInk,
                  ),
                ),
                Text(
                  'MODULE ${current.code} // ${current.tag}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: tokens.chassisActive,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _showAppearance,
            tooltip: widget.onAppearance == null ? '切换明暗' : '皮肤',
            icon: Icon(
              widget.themeMode == ThemeMode.dark
                  ? Icons.dark_mode_rounded
                  : Icons.contrast_rounded,
              size: 18,
              color: tokens.chassisInk,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RheinmetallBackdrop(child: body),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        destinations: [
          for (final d in _destinations)
            NavigationDestination(icon: Icon(d.icon), label: d.label),
        ],
      ),
    );
  }

  Widget _buildWindowTitlebar(RheinmetallTokens tokens) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [tokens.chassisPanel, tokens.chassis],
        ),
        border: Border(
          bottom: BorderSide(color: tokens.chassisBorder, width: 0.9),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 84),
          Container(width: 3, height: 12, color: tokens.amber),
          const SizedBox(width: 9),
          Text(
            'ZIME',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
              color: tokens.chassisInk,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '//',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: tokens.chassisActive,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            'CONTROL CENTER',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.3,
              color: tokens.chassisMuted,
            ),
          ),
          const Spacer(),
          Container(width: 4, height: 4, color: tokens.chassisActive),
          const SizedBox(width: 7),
          Text(
            'DESKTOP // LOCAL',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 8,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
              color: tokens.chassisMuted.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }

  Widget _buildDesktopSidebar(ColorScheme cs, RheinmetallTokens tokens) {
    return Container(
      width: 244,
      decoration: BoxDecoration(
        color: tokens.chassis,
        border: Border(
          right: BorderSide(color: tokens.chassisBorder, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 16, 15),
            child: Row(
              children: [
                const RheinmetallLogoMark(size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ZIME HUB',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                          height: 1,
                          color: tokens.chassisInk,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 1.5,
                            color: tokens.amber,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              'RHEINMETALL // DESKTOP',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: tokens.chassisActive,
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
          const RheinmetallHazardStripe(height: 2),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showTelemetry = constraints.maxHeight >= 430;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.only(top: 14, bottom: 4),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 0, 16, 8),
                            child: Row(
                              children: [
                                Text(
                                  'MODULES',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.5,
                                    color: tokens.chassisMuted,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${_destinations.length.toString().padLeft(2, '0')} UNITS',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 8,
                                    letterSpacing: 0.9,
                                    color: tokens.chassisMuted.withValues(
                                      alpha: 0.65,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (int i = 0; i < _destinations.length; i++)
                            _buildRailItem(
                              cs,
                              tokens,
                              i,
                              _destinations[i].label,
                              _destinations[i].icon,
                            ),
                        ],
                      ),
                    ),
                    if (showTelemetry) _buildSidebarTelemetry(tokens),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: OutlinedButton.icon(
                        onPressed: _showAppearance,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          foregroundColor: tokens.chassisInk,
                          backgroundColor: tokens.chassisPanel,
                          side: BorderSide(
                            color: tokens.chassisBorder,
                            width: 0.85,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                          textStyle: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                        icon: Icon(
                          switch (widget.themeMode) {
                            ThemeMode.dark => Icons.dark_mode_rounded,
                            ThemeMode.light => Icons.light_mode_rounded,
                            ThemeMode.system => Icons.brightness_auto_rounded,
                          },
                          size: 14,
                          color: tokens.chassisActive,
                        ),
                        label: Text(widget.onAppearance != null
                            ? '皮肤 // ${widget.skin?.name ?? "默认外观"}'
                            : switch (widget.themeMode) {
                          ThemeMode.system => '外观 // 跟随系统',
                          ThemeMode.dark => '外观 // 暗色枪灰',
                          ThemeMode.light => '外观 // 亮色钛银',
                        }, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(
                        'ZIME CONTROL SYSTEM // FLUTTER',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 7.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                          color: tokens.chassisMuted.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarTelemetry(RheinmetallTokens tokens) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 8),
      decoration: BoxDecoration(
        color: tokens.chassisPanel,
        border: Border.all(color: tokens.chassisBorder, width: 0.85),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 3, height: 10, color: tokens.amber),
              const SizedBox(width: 8),
              Text(
                'SYSTEM LINK',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: tokens.chassisMuted,
                ),
              ),
              const Spacer(),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: tokens.success,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: tokens.success.withValues(alpha: 0.45),
                      blurRadius: 5,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          _sidebarStat(
            tokens,
            'RUST CORE',
            _rust.isLoaded ? 'ONLINE' : 'FALLBACK',
            _rust.isLoaded ? tokens.success : tokens.amber,
          ),
          _sidebarStat(
            tokens,
            'PLATFORM',
            Platform.operatingSystem.toUpperCase(),
            tokens.chassisActive,
          ),
          _sidebarStat(tokens, 'DATA BUS', 'LOCAL', tokens.success),
        ],
      ),
    );
  }

  Widget _sidebarStat(
    RheinmetallTokens tokens,
    String label,
    String value,
    Color dotColor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(width: 4, height: 4, color: dotColor),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: tokens.chassisMuted,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: tokens.chassisInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTopbar(ColorScheme cs, RheinmetallTokens tokens) {
    final current = _destinations[_selectedIndex];
    return Container(
      height: 78,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            cs.primary.withValues(alpha: 0.055),
            cs.surface.withValues(alpha: 0.55),
          ],
        ),
        border: Border(
          bottom: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.65),
            width: 1,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showPills = constraints.maxWidth >= 680;
          final showSubtitle = constraints.maxWidth >= 500;
          return Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(width: 14, height: 1.5, color: tokens.amber),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'MODULE ${current.code} // ${current.tag}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.6,
                              color: cs.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          current.label,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            height: 1.05,
                            color: cs.onSurface,
                          ),
                        ),
                        if (showSubtitle) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                current.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (showPills) ...[
                const SizedBox(width: 12),
                RheinmetallStatusPill(
                  label: 'RUST FFI',
                  value: _rust.isLoaded ? 'ONLINE' : 'FALLBACK',
                  online: _rust.isLoaded,
                  amber: !_rust.isLoaded,
                ),
                const SizedBox(width: 10),
                const RheinmetallStatusPill(label: 'STORE', value: 'LOCAL'),
              ],
              const SizedBox(width: 10),
              Tooltip(
                message: '刷新当前数据',
                child: IconButton(
                  onPressed: _reloadData,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRailItem(
    ColorScheme cs,
    RheinmetallTokens tokens,
    int index,
    String label,
    IconData icon,
  ) {
    final active = _selectedIndex == index;
    final code = _destinations[index].code;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(2),
          hoverColor: Colors.white.withValues(alpha: 0.045),
          splashColor: cs.primary.withValues(alpha: 0.12),
          onTap: () => setState(() => _selectedIndex = index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 42,
            decoration: BoxDecoration(
              gradient: active
                  ? LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        cs.primary.withValues(alpha: 0.22),
                        cs.primary.withValues(alpha: 0.04),
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: active
                    ? cs.primary.withValues(alpha: 0.55)
                    : Colors.transparent,
                width: 0.85,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 3,
                    color: active ? tokens.chassisActive : Colors.transparent,
                  ),
                  const SizedBox(width: 10),
                  Center(
                    child: Text(
                      code,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 9,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        letterSpacing: 0.8,
                        color: active
                            ? tokens.chassisActive
                            : tokens.chassisMuted.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Center(
                    child: Icon(
                      icon,
                      size: 16,
                      color: active
                          ? tokens.chassisActive
                          : tokens.chassisMuted,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: active
                              ? tokens.chassisInk
                              : tokens.chassisMuted,
                        ),
                      ),
                    ),
                  ),
                  if (active)
                    Center(
                      child: Container(
                        width: 5,
                        height: 5,
                        color: tokens.amber,
                      ),
                    ),
                  const SizedBox(width: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 输入统计
  // ---------------------------------------------------------------------------

  Widget _buildStatsTab(ColorScheme cs) {
    final tokens = RheinmetallTokens.of(context);
    StatsSnapshot? selectedNode;
    if (_statsFilterPath != null) {
      for (final snapshot in _statsBundle.snapshots) {
        if (snapshot.path == _statsFilterPath) selectedNode = snapshot;
      }
    }
    final viewingNode = selectedNode != null;
    final stats = selectedNode?.record ?? _statsBundle.merged;
    final maxHour = stats.hours.fold<int>(1, (a, b) => a > b ? a : b);
    final days = stats.sortedDays;
    final recentDays = days.length > 14 ? days.sublist(days.length - 14) : days;
    final maxDay = recentDays.fold<int>(
      1,
      (a, e) => e.value[kDayChars] > a ? e.value[kDayChars] : a,
    );
    final combos = stats.comboList;
    final localCount = _statsBundle.snapshots.where((s) => s.isLocal).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      children: [
        RheinmetallCard(
          title: viewingNode
              ? '单节点统计 · ${selectedNode.label}'
              : 'N 端合并输入统计（${_statsBundle.usedRust ? 'Rust zime-core 实时聚合' : 'Dart 兜底合并'}）',
          trailing: OutlinedButton(
            onPressed: _reloadData,
            child: const Text('刷新', style: TextStyle(fontSize: 12)),
          ),
          children: [
            if (_statsBundle.snapshots.isEmpty)
              Text(
                '未在 $_userDir 找到 typing_stats 文件。开始使用 ZIME 输入后这里会出现真实统计数据。',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              )
            else ...[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ChoiceChip(
                    label: Text(
                      '全部节点合并（${_statsBundle.snapshots.length}）',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: !viewingNode,
                    onSelected: (_) => setState(() => _statsFilterPath = null),
                  ),
                  for (final snapshot in _statsBundle.snapshots)
                    ChoiceChip(
                      label: Text(
                        snapshot.label,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      selected: _statsFilterPath == snapshot.path,
                      onSelected: (_) => setState(
                        () =>
                            _statsFilterPath = _statsFilterPath == snapshot.path
                            ? null
                            : snapshot.path,
                      ),
                    ),
                ],
              ),
              if (viewingNode)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '当前仅展示该节点的独立统计；选择“全部节点合并”查看跨端 G-Counter 合并结果。',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 14,
                runSpacing: 10,
                children: [
                  _metricTile(cs, '累计字数', _fmtInt(stats.chars)),
                  _metricTile(cs, '今日字数', _fmtInt(stats.todayChars)),
                  _metricTile(cs, '累计按键', _fmtInt(stats.keys)),
                  _metricTile(cs, '最快速度', '${stats.bestSpeed} 字/分'),
                  _metricTile(
                    cs,
                    '平均速度',
                    stats.typingSpeed == null
                        ? '—'
                        : '${stats.typingSpeed!.toStringAsFixed(1)} 字/分',
                  ),
                  _metricTile(cs, '首选率', _percent(stats.firstPickRate)),
                  _metricTile(cs, '退格率', _percent(stats.deleteRate)),
                  _metricTile(
                    cs,
                    '平均码长',
                    stats.keysPerChar == null
                        ? '—'
                        : stats.keysPerChar!.toStringAsFixed(2),
                  ),
                  _metricTile(cs, '输入时长', formatDuration(stats.durationMs)),
                  _metricTile(cs, '纠错次数', _fmtInt(stats.corrections)),
                  _metricTile(
                    cs,
                    '关联节点',
                    '${_statsBundle.snapshots.length - localCount} 台',
                  ),
                ],
              ),
              if (_statsBundle.warning != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _statsBundle.warning!,
                    style: TextStyle(fontSize: 11.5, color: cs.error),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(width: 2, height: 11, color: cs.primary),
                  const SizedBox(width: 7),
                  Text(
                    '键盘按键热力图',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              RheinmetallKeyboardHeatmap(stats: stats),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(width: 2, height: 11, color: cs.primary),
                  const SizedBox(width: 7),
                  Text(
                    '24 小时输入分布（按键数）',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                decoration: BoxDecoration(
                  color: tokens.panelWell.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.55),
                    width: 0.75,
                  ),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 92,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (int i = 0; i < 4; i++)
                                  Container(
                                    height: 1,
                                    color: cs.outlineVariant.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Positioned.fill(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (int h = 0; h < 24; h++)
                                  Expanded(
                                    child: Tooltip(
                                      message:
                                          '$h 时 · ${_fmtInt(stats.hours[h])}',
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 1.2,
                                        ),
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: Container(
                                            height: stats.hours[h] > 0
                                                ? (stats.hours[h] /
                                                          maxHour *
                                                          84)
                                                      .clamp(4.0, 84.0)
                                                : 2.0,
                                            decoration: BoxDecoration(
                                              gradient: stats.hours[h] > 0
                                                  ? LinearGradient(
                                                      begin:
                                                          Alignment.topCenter,
                                                      end: Alignment
                                                          .bottomCenter,
                                                      colors: [
                                                        h == maxHour
                                                            ? tokens.amber
                                                            : Color.lerp(
                                                                cs.primary,
                                                                Colors.white,
                                                                0.12,
                                                              )!,
                                                        h == maxHour
                                                            ? tokens.amber
                                                                  .withValues(
                                                                    alpha: 0.55,
                                                                  )
                                                            : cs.primary
                                                                  .withValues(
                                                                    alpha: 0.55,
                                                                  ),
                                                      ],
                                                    )
                                                  : null,
                                              color: stats.hours[h] > 0
                                                  ? null
                                                  : cs.outlineVariant
                                                        .withValues(alpha: 0.4),
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                    top: Radius.circular(1),
                                                  ),
                                            ),
                                          ),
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
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final h in const [0, 6, 12, 18, 23])
                          Text(
                            '${h.toString().padLeft(2, '0')}H',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(width: 2, height: 11, color: cs.primary),
                  const SizedBox(width: 7),
                  Text(
                    '输入方式分布',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _sourceDistribution(cs, stats),
            ],
          ],
        ),
        if (recentDays.isNotEmpty) ...[
          const SizedBox(height: 20),
          RheinmetallCard(
            title: '近期每日输入趋势（最近 ${recentDays.length} 天）',
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                decoration: BoxDecoration(
                  color: tokens.panelWell.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.55),
                    width: 0.75,
                  ),
                ),
                child: SizedBox(
                  height: 124,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (int i = 0; i < 4; i++)
                              Container(
                                height: 1,
                                color: cs.outlineVariant.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Positioned.fill(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final e in recentDays)
                              Expanded(
                                child: Tooltip(
                                  message:
                                      '${dayIndexToDateString(e.key)} · ${_fmtInt(e.value[kDayChars])} 字 · ${_fmtInt(e.value[kDayKeys])} 键',
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.bottomCenter,
                                            child: Container(
                                              width: 14,
                                              height: e.value[kDayChars] > 0
                                                  ? (e.value[kDayChars] /
                                                            maxDay *
                                                            84)
                                                        .clamp(4.0, 84.0)
                                                  : 2.0,
                                              decoration: BoxDecoration(
                                                gradient: e.value[kDayChars] > 0
                                                    ? LinearGradient(
                                                        begin:
                                                            Alignment.topCenter,
                                                        end: Alignment
                                                            .bottomCenter,
                                                        colors: [
                                                          Color.lerp(
                                                            cs.primary,
                                                            Colors.white,
                                                            0.12,
                                                          )!,
                                                          cs.primary.withValues(
                                                            alpha: 0.55,
                                                          ),
                                                        ],
                                                      )
                                                    : null,
                                                color: e.value[kDayChars] > 0
                                                    ? null
                                                    : cs.outlineVariant
                                                          .withValues(
                                                            alpha: 0.4,
                                                          ),
                                                borderRadius:
                                                    const BorderRadius.vertical(
                                                      top: Radius.circular(1),
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          dayIndexToShortDate(e.key)
                                              .substring(3),
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 9,
                                            fontWeight: FontWeight.w500,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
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
              ),
              const SizedBox(height: 12),
              Text(
                'MAX // ${dayIndexToDateString(stats.bestDay)} · ${_fmtInt(stats.bestDayChars)} 字',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
        if (combos.isNotEmpty) ...[
          const SizedBox(height: 20),
          RheinmetallCard(
            title: '输入方式 / 键盘方案对比',
            children: [
              _comboTableHeader(cs),
              for (final c in combos) _comboRow(cs, c),
            ],
          ),
        ],
        if (stats.topWrongPairs().isNotEmpty ||
            stats.fixes.any((v) => v > 0)) ...[
          const SizedBox(height: 20),
          RheinmetallCard(
            title: '纠错与错键分析',
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 12,
                children: [
                  for (int i = 0; i < kFixLabels.length; i++)
                    _metricTile(
                      cs,
                      '${kFixLabels[i]}纠错',
                      _fmtInt(stats.fixes[i]),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              for (final wp in stats.topWrongPairs())
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        '想按 ${wp.intended} 按成 ${wp.typed}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${wp.count} 次',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (_statsBundle.snapshots.isNotEmpty) ...[
          const SizedBox(height: 20),
          RheinmetallCard(
            title: '统计快照来源（点击某行可单独筛选该节点）',
            children: [
              for (final s in _statsBundle.snapshots)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(2),
                    onTap: () => setState(
                      () => _statsFilterPath = _statsFilterPath == s.path
                          ? null
                          : s.path,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainer,
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(
                          color: _statsFilterPath == s.path
                              ? cs.primary
                              : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            s.isLocal
                                ? Icons.laptop_mac_rounded
                                : Icons.phone_android_rounded,
                            size: 15,
                            color: s.isLocal ? cs.primary : cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.label,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  s.path,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 10.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${_fmtInt(s.record.chars)} 字 · ${_fmtInt(s.record.keys)} 键',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            _statsFilterPath == s.path
                                ? Icons.filter_alt_rounded
                                : Icons.chevron_right_rounded,
                            size: 15,
                            color: _statsFilterPath == s.path
                                ? cs.primary
                                : cs.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _sourceDistribution(ColorScheme cs, TypingStatsRecord stats) {
    final maxVal = stats.sources.fold<int>(1, (a, b) => a > b ? a : b);
    return Column(
      children: [
        for (int i = 0; i < kSourceLabels.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2.5),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text(
                    kSourceLabels[i],
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: stats.sources[i] / maxVal,
                      minHeight: 7,
                      backgroundColor: cs.surfaceContainerHigh,
                      color: stats.sources[i] > 0
                          ? cs.primary
                          : Colors.transparent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 60,
                  child: Text(
                    _fmtInt(stats.sources[i]),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _comboTableHeader(ColorScheme cs) {
    final style = TextStyle(
      fontFamily: 'monospace',
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
      color: cs.onSurfaceVariant,
    );
    return Container(
      padding: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.55),
            width: 0.8,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text('方案', style: style)),
          Expanded(
            flex: 2,
            child: Text('字数', textAlign: TextAlign.right, style: style),
          ),
          Expanded(
            flex: 2,
            child: Text('速度', textAlign: TextAlign.right, style: style),
          ),
          Expanded(
            flex: 2,
            child: Text('首选率', textAlign: TextAlign.right, style: style),
          ),
          Expanded(
            flex: 2,
            child: Text('天数', textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }

  Widget _comboRow(ColorScheme cs, ComboStat c) {
    const mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
    );
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: cs.surfaceContainer.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.35),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              c.label.isEmpty ? c.id : c.label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              _fmtInt(c.chars),
              textAlign: TextAlign.right,
              style: mono,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              c.speed == null ? '—' : c.speed!.toStringAsFixed(1),
              textAlign: TextAlign.right,
              style: mono,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              _percent(c.firstPickRate),
              textAlign: TextAlign.right,
              style: mono,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text('${c.days}', textAlign: TextAlign.right, style: mono),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 短语与词库
  // ---------------------------------------------------------------------------

  Widget _buildPhrasesTab(ColorScheme cs) {
    return DictionarySettingsPage(
      host: _dictionaryService,
      embedded: true,
      extraTabs: [
        (title: '记忆与备份', child: _buildMemoryBackupTab(cs)),
      ],
    );
  }

  Widget _buildMemoryBackupTab(ColorScheme cs) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        RheinmetallCard(
          title: '跨端便携备份（JSON v1 · 兼容 Android ZIME）',
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: _backupBusy ? null : _importPortableBackup,
                  icon: const Icon(Icons.file_upload_outlined, size: 15),
                  label: const Text('导入跨端 JSON…', style: TextStyle(fontSize: 12)),
                ),
                OutlinedButton.icon(
                  onPressed: _backupBusy ? null : _exportPortableBackup,
                  icon: const Icon(Icons.file_download_outlined, size: 15),
                  label: const Text('导出跨端 JSON…', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (_backupMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _backupMessage,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _backupMessageIsError ? cs.error : cs.primary,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Text(
              '导出会包含当前偏好、打字设置与自定义短语；导入会合并短语与分类词库，并由 Rust 核心写入数据目录。',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: '我的输入记忆（已学习个人词 · ${_learnedWords.length} 条）',
          trailing: OutlinedButton(
            onPressed: () {
              setState(() {
                _learnedWords = loadLearnedWords(_userDir);
              });
            },
            child: const Text('刷新', style: TextStyle(fontSize: 12)),
          ),
          children: [
            TextField(
              controller: _learnedSearchCtrl,
              decoration: const InputDecoration(
                hintText: '搜索已学词条或拼音编码…',
                prefixIcon: Icon(Icons.search_rounded, size: 16),
              ),
              onChanged: (v) => setState(() => _learnedQuery = v),
            ),
            const SizedBox(height: 12),
            ..._buildLearnedWordRows(cs),
          ],
        ),
      ],
    );
  }

  // ignore: unused_element
  Widget _buildLegacyPhrasesTab(ColorScheme cs) {
    final query = _phraseQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _phrases
        : _phrases
              .where(
                (p) =>
                    p.code.toLowerCase().contains(query) ||
                    p.text.toLowerCase().contains(query),
              )
              .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      children: [
        RheinmetallCard(
          title: '自定义短语（Rust zime-core 直连读写 · 共 ${_phrases.length} 条）',
          trailing: OutlinedButton(
            onPressed: _reloadData,
            child: const Text('刷新', style: TextStyle(fontSize: 12)),
          ),
          children: [
            Row(
              children: [
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _codeCtrl,
                    decoration: const InputDecoration(hintText: '编码如 dz'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _textCtrl,
                    decoration: const InputDecoration(hintText: '短语内容'),
                    onSubmitted: (_) => _addPhrase(),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: _addPhrase,
                  child: const Text('添加'),
                ),
              ],
            ),
            if (_phraseMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _phraseMessage,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _phraseMessageIsError ? cs.error : cs.primary,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _phraseSearchCtrl,
              decoration: InputDecoration(
                hintText: '搜索编码或短语内容…',
                prefixIcon: const Icon(Icons.search_rounded, size: 16),
                suffixIcon: _phraseQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 15),
                        onPressed: () {
                          _phraseSearchCtrl.clear();
                          setState(() => _phraseQuery = '');
                        },
                      ),
              ),
              onChanged: (v) => setState(() => _phraseQuery = v),
            ),
            const SizedBox(height: 14),
            if (_phrases.isEmpty)
              Text(
                '暂无自定义短语（数据目录：$_userDir）',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              )
            else if (filtered.isEmpty)
              Text(
                '没有匹配「$_phraseQuery」的短语',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              )
            else
              for (final p in filtered.take(200))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 82,
                          child: Text(
                            p.code,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cs.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            p.text,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (p.weight != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Text(
                              'w${p.weight}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        IconButton(
                          tooltip: '编辑短语 / 调整权重',
                          icon: Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: cs.onSurfaceVariant,
                          ),
                          onPressed: () => _editPhrase(p),
                        ),
                        IconButton(
                          tooltip: '删除短语',
                          icon: Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: cs.error,
                          ),
                          onPressed: () => _deletePhrase(p),
                        ),
                      ],
                    ),
                  ),
                ),
            if (filtered.length > 200)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '仅显示前 200 条，请用搜索缩小范围',
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: '跨端便携备份（JSON v1 · 兼容 Android ZIME）',
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: _backupBusy ? null : _importPortableBackup,
                  icon: const Icon(Icons.file_upload_outlined, size: 15),
                  label: const Text(
                    '导入跨端 JSON…',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _backupBusy ? null : _exportPortableBackup,
                  icon: const Icon(Icons.file_download_outlined, size: 15),
                  label: const Text(
                    '导出跨端 JSON…',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            if (_backupMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _backupMessage,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _backupMessageIsError ? cs.error : cs.primary,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Text(
              '导出会包含当前偏好、打字设置与自定义短语；导入会合并短语与分类词库，并由 Rust 核心写入数据目录。',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title:
              '细胞词库（内置 ${_dicts.builtins.length} 个 · 自定义 ${_dicts.customs.length} 个 · 已启用 ${_dicts.enabledCount} 个 · 共 ${_fmtInt(_dicts.totalEntries)} 条目）',
          trailing: FilledButton.icon(
            onPressed: () {
              setState(() {
                _dicts = loadDictionaryCatalog(
                  _userDir,
                  sharedDataDir: _dicts.sharedDataDir,
                );
              });
            },
            icon: const Icon(Icons.refresh_rounded, size: 15),
            label: const Text('重新扫描', style: TextStyle(fontSize: 12)),
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dictImportPathCtrl,
                    decoration: const InputDecoration(
                      hintText: '导入本地词库文件路径（.dict.yaml / 制表符 .txt）',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: _pickDictImportPath,
                  icon: const Icon(Icons.folder_open_rounded, size: 15),
                  label: const Text('选择文件', style: TextStyle(fontSize: 12)),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: _importDictionary,
                  icon: const Icon(Icons.file_download_rounded, size: 15),
                  label: const Text('导入词库', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (_dictMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _dictMessage,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _dictMessageIsError ? cs.error : cs.primary,
                  ),
                ),
              ),
            if (_dicts.items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '未发现词库。请确认 SharedSupport 目录或 ~/Library/ZIME/cell_custom_*.dict.yaml。\nSharedSupport: ${_dicts.sharedDataDir}',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              )
            else ...[
              for (final category in _dicts.categories) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 8),
                  child: Text(
                    '$category · ${_dicts.items.where((d) => d.category == category).length} 个',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cs.primary,
                    ),
                  ),
                ),
                for (final d in _dicts.items.where(
                  (d) => d.category == category,
                ))
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          d.isBuiltin
                              ? Icons.public_rounded
                              : Icons.extension_rounded,
                          size: 15,
                          color: d.isBuiltin ? cs.onSurfaceVariant : cs.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                d.name,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                d.id,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 82,
                          child: Text(
                            '${_fmtInt(d.entryCount)} 条',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 36,
                          child: Text(
                            d.enabled ? '已启用' : '未启用',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: d.enabled
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Material(
                          type: MaterialType.transparency,
                          child: RheinmetallSwitch(
                            value: d.enabled,
                            onChanged: (v) => _toggleDictionary(d, v),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              Text(
                'Manifest: ${_dicts.manifestPath ?? '未找到（使用空清单）'}\nSharedSupport: ${_dicts.sharedDataDir}',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  height: 1.55,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: '我的输入记忆（已学习个人词 · ${_learnedWords.length} 条）',
          trailing: OutlinedButton(
            onPressed: () {
              setState(() {
                _learnedWords = loadLearnedWords(_userDir);
              });
            },
            child: const Text('刷新', style: TextStyle(fontSize: 12)),
          ),
          children: [
            TextField(
              controller: _learnedSearchCtrl,
              decoration: const InputDecoration(
                hintText: '搜索已学词条或拼音编码…',
                prefixIcon: Icon(Icons.search_rounded, size: 16),
              ),
              onChanged: (v) => setState(() => _learnedQuery = v),
            ),
            const SizedBox(height: 12),
            ..._buildLearnedWordRows(cs),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildLearnedWordRows(ColorScheme cs) {
    final query = _learnedQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _learnedWords
        : _learnedWords
              .where(
                (e) =>
                    e.word.toLowerCase().contains(query) ||
                    e.code.toLowerCase().contains(query),
              )
              .toList();
    if (filtered.isEmpty) {
      return [
        Text(
          _learnedWords.isEmpty
              ? '暂无个人养成词，打字选词后点击「刷新」即可查看。'
              : '没有匹配「$_learnedQuery」的个人词',
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      ];
    }
    return [
      for (final entry in filtered.take(40))
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          decoration: BoxDecoration(
            color: cs.surfaceContainer,
            borderRadius: BorderRadius.circular(2),
          ),
          child: Row(
            children: [
              Text(
                entry.word,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  entry.code,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '×${entry.commits}',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: cs.primary,
                ),
              ),
              const SizedBox(width: 10),
              TextButton(
                onPressed: () => _pinLearnedWord(entry),
                child: const Text('置顶', style: TextStyle(fontSize: 11.5)),
              ),
              IconButton(
                tooltip: '删除误学词',
                icon: Icon(Icons.delete_outline, size: 15, color: cs.error),
                onPressed: () => _deleteLearnedWord(entry),
              ),
            ],
          ),
        ),
    ];
  }

  void _pinLearnedWord(LearnedWordEntry entry) {
    final code = entry.code.replaceAll(' ', '').toLowerCase();
    if (!_rust.phraseCodeValid(code)) {
      setState(() {
        _dictMessageIsError = true;
        _dictMessage = '编码「$code」不合法，需为 1-32 位小写字母';
      });
      return;
    }
    final phrases = _rust.loadPhrases(_userDir);
    if (phrases.any((p) => p.code == code && p.text == entry.word)) {
      setState(() {
        _dictMessageIsError = false;
        _dictMessage = '「${entry.word}」已在自定义短语中';
      });
      return;
    }
    phrases.add(ZimePhrase(code: code, text: entry.word, weight: 100));
    final ok = _rust.savePhrases(_userDir, phrases);
    setState(() {
      _phrases = _rust.loadPhrases(_userDir);
      _dictMessageIsError = !ok;
      _dictMessage = ok
          ? '已将「${entry.word}」置顶到自定义短语（权重 100，重新部署后生效）'
          : '置顶失败：无法写入 custom_phrase.txt';
    });
  }

  Future<void> _deleteLearnedWord(LearnedWordEntry entry) async {
    final ok = deleteLearnedWord(_userDir, entry.code, entry.word);
    if (ok) {
      await ZimeNativeBridge.syncNativeUserData();
    }
    setState(() {
      _learnedWords = loadLearnedWords(_userDir);
      _dictMessageIsError = !ok;
      _dictMessage = ok
          ? '已删除误学词「${entry.word}」，原生 ZIME 将同步 userdb 并清理'
          : '删除误学词失败：无法写入清理标记';
    });
  }

  Future<void> _exportPortableBackup() async {
    if (!_rust.supportsPortableBackup) {
      setState(() {
        _backupMessageIsError = true;
        _backupMessage = 'Rust 核心未加载跨端备份函数（zime_backup_*）';
      });
      return;
    }
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final target = await pickSavePath(
      title: '导出 ZIME 跨端备份',
      defaultName: 'ZIME-backup-$stamp.json',
      defaultDir: _userDir,
    );
    if (target == null) return;
    setState(() => _backupBusy = true);
    try {
      final prefsJson = jsonEncode({
        'source': Platform.isMacOS ? 'macos' : Platform.operatingSystem,
        'preferences': {
          'activeSchemaId': _activeSchemaId,
          'orientation': _nativeOrientation,
          'theme': _nativeTheme,
        },
        'shared': {
          'Theme': _nativeTheme == 'glass' ? 'system' : _nativeTheme,
          'FontSize': _nativeFontSize.round(),
          'CandidateComments': _nativeCommentMode,
          'PreeditPosition': _nativePreeditPosition,
          'TraditionalOutput': _nativeTraditional,
          'ChinesePunctuation': _nativeChinesePunctuation,
          'NeighborCorrection': _nativeNeighbor,
          'Prediction': true,
          'MixedInput': true,
        },
        'typing': {
          'Prediction': true,
          'Continuous': true,
          'MixedInput': true,
          'NeighborCorrection': _nativeNeighbor,
        },
      });
      final exported = _rust.exportPortableBackup(prefsJson, _userDir);
      if (exported == null) {
        setState(() {
          _backupMessageIsError = true;
          _backupMessage = '导出失败：Rust 核心返回空数据';
        });
        return;
      }
      await File(target).writeAsString(exported);
      setState(() {
        _backupMessageIsError = false;
        _backupMessage = '已导出跨端备份（${_phrases.length} 条短语）：$target';
      });
    } catch (e) {
      setState(() {
        _backupMessageIsError = true;
        _backupMessage = '导出失败：$e';
      });
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<void> _importPortableBackup() async {
    if (!_rust.supportsPortableBackup) {
      setState(() {
        _backupMessageIsError = true;
        _backupMessage = 'Rust 核心未加载跨端备份函数（zime_backup_*）';
      });
      return;
    }
    final path = await pickLocalFile(title: '选择 ZIME 跨端备份 JSON');
    if (path == null) return;
    setState(() => _backupBusy = true);
    try {
      final content = await File(path).readAsString();
      final result = _rust.importPortableBackup(content, _userDir);
      if (result == null) {
        setState(() {
          _backupMessageIsError = true;
          _backupMessage = '导入失败：Rust 核心返回空结果';
        });
        return;
      }
      if (result['ok'] != true) {
        setState(() {
          _backupMessageIsError = true;
          _backupMessage = '导入失败：${result['error'] ?? '未知错误'}';
        });
        return;
      }
      final summary = result['summary'];
      final importedPhrases = summary is Map ? summary['imported_phrases'] : 0;
      final importedDicts = summary is Map
          ? summary['imported_dictionaries']
          : 0;
      final shared = result['shared'];
      if (shared is Map) {
        _applyImportedSharedPrefs(shared);
      } else if (result['typing'] is Map) {
        final typing = result['typing'] as Map;
        if (typing['NeighborCorrection'] is bool) {
          _nativeNeighbor = typing['NeighborCorrection'] as bool;
        }
      }
      if (_native.isSupported) {
        _writeNativePreferences();
        await _applyNativeSyncConfig();
      }
      _loadData();
      setState(() {
        _backupMessageIsError = false;
        _backupMessage = '导入成功：新增 $importedPhrases 条短语，$importedDicts 个词库';
      });
    } catch (e) {
      setState(() {
        _backupMessageIsError = true;
        _backupMessage = '导入失败：$e';
      });
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  void _applyImportedSharedPrefs(Map<dynamic, dynamic> shared) {
    final theme = shared['Theme'];
    if (theme is String) {
      _nativeTheme = theme == 'glass' ? 'glass' : theme;
    }
    final fontSize = shared['FontSize'];
    if (fontSize is num && fontSize >= 12 && fontSize <= 44) {
      _nativeFontSize = fontSize.clamp(12, 24).toDouble();
    }
    final comments = shared['CandidateComments'];
    if (comments == 'auto' || comments == 'show' || comments == 'hide') {
      _nativeCommentMode = comments as String;
    }
    final preedit = shared['PreeditPosition'];
    if (preedit == 'inline' || preedit == 'candidate') {
      _nativePreeditPosition = preedit as String;
    }
    final traditional = shared['TraditionalOutput'];
    if (traditional is bool) _nativeTraditional = traditional;
    final punct = shared['ChinesePunctuation'];
    if (punct is bool) _nativeChinesePunctuation = punct;
    final corr = shared['NeighborCorrection'];
    if (corr is bool) _nativeNeighbor = corr;
  }

  Future<void> _editPhrase(ZimePhrase phrase) async {
    final codeCtrl = TextEditingController(text: phrase.code);
    final textCtrl = TextEditingController(text: phrase.text);
    final weightCtrl = TextEditingController(text: '${phrase.weight ?? 1}');
    var dialogError = '';
    final updated = await showDialog<({String code, String text, int weight})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void submit() {
            final c = codeCtrl.text.trim().toLowerCase();
            final t = textCtrl.text.trim();
            final w = int.tryParse(weightCtrl.text.trim());
            if (!_rust.phraseCodeValid(c)) {
              setDialogState(() => dialogError = '编码需为 1-32 位小写字母（a-z）');
              return;
            }
            if (t.isEmpty) {
              setDialogState(() => dialogError = '短语内容不能为空');
              return;
            }
            if (w == null || w < 0 || w > 999999) {
              setDialogState(() => dialogError = '权重需为 0-999999 的整数');
              return;
            }
            final duplicate = _phrases.any(
              (p) =>
                  p.code == c &&
                  !(p.code == phrase.code && p.text == phrase.text),
            );
            if (duplicate) {
              setDialogState(() => dialogError = '编码「$c」已被其他短语占用');
              return;
            }
            Navigator.pop(ctx, (code: c, text: t, weight: w));
          }

          return AlertDialog(
            title: const Text('编辑短语', style: TextStyle(fontSize: 16)),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: codeCtrl,
                    decoration: const InputDecoration(
                      labelText: '编码（1-32 位小写字母）',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textCtrl,
                    decoration: const InputDecoration(labelText: '短语内容'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: weightCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '权重（越大越靠前）'),
                    onSubmitted: (_) => submit(),
                  ),
                  if (dialogError.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        dialogError,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(onPressed: submit, child: const Text('保存')),
            ],
          );
        },
      ),
    );
    codeCtrl.dispose();
    textCtrl.dispose();
    weightCtrl.dispose();
    if (updated == null) return;
    final next = _phrases
        .map(
          (p) => p.code == phrase.code && p.text == phrase.text
              ? ZimePhrase(
                  code: updated.code,
                  text: updated.text,
                  weight: updated.weight,
                )
              : p,
        )
        .toList();
    if (_rust.savePhrases(_userDir, next)) {
      setState(() {
        _phrases = next;
        _phraseMessage = '已更新短语 ${updated.code}（权重 ${updated.weight}）';
        _phraseMessageIsError = false;
      });
    } else {
      setState(() {
        _phraseMessage = '保存失败：Rust 核心未加载或写入 custom_phrase.txt 出错';
        _phraseMessageIsError = true;
      });
    }
  }

  void _toggleDictionary(CellDictionaryInfo dict, bool enable) {
    final current = readEnabledDictionaryIds(_userDir);
    final next = [...current];
    if (enable) {
      if (!next.contains(dict.id)) next.add(dict.id);
    } else {
      next.remove(dict.id);
    }
    final ok = saveEnabledDictionaryIds(
      _userDir,
      next,
      sharedDataDir: _dicts.sharedDataDir,
    );
    var nativeOk = true;
    if (ok && _native.isSupported) {
      nativeOk = _native.writeStringArray('zime.dictionaries.enabledIds', next);
      if (nativeOk) unawaited(ZimeNativeBridge.notifyPreferencesChanged());
    }
    setState(() {
      _dicts = loadDictionaryCatalog(
        _userDir,
        sharedDataDir: _dicts.sharedDataDir,
      );
      _dictMessage = ok
          ? '已${enable ? '启用' : '停用'}「${dict.name}」，当前启用 ${_dicts.enabledCount} 个词库${_native.isSupported ? (nativeOk ? '，已同步${Platform.isMacOS ? '原生偏好' : '本机配置'}' : '，但本机配置写入失败') : ''}（重启 ZIME 或重新部署后生效）'
          : '词库状态保存失败：无法写入 rime_ice.dict.yaml';
      _dictMessageIsError = !ok;
    });
  }

  Future<void> _pickDictImportPath() async {
    final path = await pickLocalFile(title: '选择要导入的词库文件');
    if (path == null || !mounted) return;
    setState(() => _dictImportPathCtrl.text = path);
  }

  void _importDictionary() {
    final path = _dictImportPathCtrl.text.trim();
    if (path.isEmpty) {
      setState(() {
        _dictMessage = '请先选择或填写词库文件路径';
        _dictMessageIsError = true;
      });
      return;
    }
    try {
      final info = importCustomDictionary(_userDir, path);
      setState(() {
        _dictImportPathCtrl.clear();
        _dicts = loadDictionaryCatalog(
          _userDir,
          sharedDataDir: _dicts.sharedDataDir,
        );
        _dictMessage =
            '已导入「${info.name}」→ ${info.id}.dict.yaml（${_fmtInt(info.entryCount)} 条），可在下方开关中启用';
        _dictMessageIsError = false;
      });
    } catch (e) {
      setState(() {
        _dictMessage = '导入失败：$e';
        _dictMessageIsError = true;
      });
    }
  }

  void _addPhrase() {
    final c = _codeCtrl.text.trim().toLowerCase();
    final t = _textCtrl.text.trim();
    if (!_rust.phraseCodeValid(c)) {
      setState(() {
        _phraseMessage = '编码需为 1-32 位小写字母（a-z）';
        _phraseMessageIsError = true;
      });
      return;
    }
    if (t.isEmpty) {
      setState(() {
        _phraseMessage = '短语内容不能为空';
        _phraseMessageIsError = true;
      });
      return;
    }
    if (_phrases.any((p) => p.code == c)) {
      setState(() {
        _phraseMessage = '编码「$c」已存在，请先删除旧短语';
        _phraseMessageIsError = true;
      });
      return;
    }
    final next = [..._phrases, ZimePhrase(code: c, text: t, weight: 1)];
    if (_rust.savePhrases(_userDir, next)) {
      _codeCtrl.clear();
      _textCtrl.clear();
      setState(() {
        _phrases = next;
        _phraseMessage = '已添加短语 $c';
        _phraseMessageIsError = false;
      });
    } else {
      setState(() {
        _phraseMessage = '保存失败：Rust 核心未加载或写入 custom_phrase.txt 出错';
        _phraseMessageIsError = true;
      });
    }
  }

  void _deletePhrase(ZimePhrase phrase) {
    final next = [..._phrases]
      ..removeWhere((p) => p.code == phrase.code && p.text == phrase.text);
    if (_rust.savePhrases(_userDir, next)) {
      setState(() {
        _phrases = next;
        _phraseMessage = '已删除短语 ${phrase.code}';
        _phraseMessageIsError = false;
      });
    } else {
      setState(() {
        _phraseMessage = '删除失败：Rust 核心未加载或写入出错';
        _phraseMessageIsError = true;
      });
    }
  }

  // ---------------------------------------------------------------------------
  // LocalSend 快传
  // ---------------------------------------------------------------------------

  Widget _buildLocalSendTab(ColorScheme cs) {
    final logs = _localSend.logs;
    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      children: [
        RheinmetallCard(
          title: 'LocalSend v2.1 局域网快传服务',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() => _scanGeneration++);
                  unawaited(_localSend.scanNearby());
                },
                icon: const Icon(Icons.radar_rounded, size: 15),
                label: const Text('扫描', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () async {
                  await _localSend.start();
                  if (mounted) setState(() {});
                },
                icon: Icon(
                  _localSend.isRunning
                      ? Icons.wifi_tethering_rounded
                      : Icons.play_arrow_rounded,
                  size: 15,
                ),
                label: Text(
                  _localSend.isRunning ? '广播在线' : '启动服务',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          children: [
            PeerRadar(
              peers: _peers,
              running: _localSend.isRunning,
              scan: _scanGeneration,
            ),
            _kvRow(cs, '服务状态', _localSend.statusText),
            _kvRow(
              cs,
              '服务归属',
              _zimeControl != null ? 'ZIME.app 主进程独占（控制面板代理）' : 'ZIME Hub',
            ),
            _kvRow(
              cs,
              '本机别名',
              _zimeControl != null
                  ? widget.settings.syncDeviceName
                  : widget.settings.localSendAlias,
            ),
            _kvRow(
              cs,
              '监听端口',
              _localSend.boundPort > 0 ? '${_localSend.boundPort}' : '—',
            ),
            _kvRow(cs, '组播发现', '$multicastAddress · UDP 53317'),
            _kvRow(cs, '接收目录', widget.settings.downloadDir),
            _kvRow(cs, '自动接收文本', _autoAcceptText ? '开启（显示在下方）' : '关闭'),
            _kvRow(
              cs,
              '自动写入剪贴板',
              _autoCopyReceivedText ? '开启（收到文本即写入系统剪贴板）' : '关闭',
            ),
            if (_localSendFeedback.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _localSendFeedback,
                  style: TextStyle(fontSize: 12, color: cs.primary),
                ),
              ),
          ],
        ),
        if (_receivedText.isNotEmpty) ...[
          const SizedBox(height: 20),
          RheinmetallCard(
            title: '最近收到的文本',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _receivedText));
                    setState(() => _localSendFeedback = '已写入系统剪贴板');
                  },
                  child: const Text('写入剪贴板', style: TextStyle(fontSize: 12)),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => setState(() => _receivedText = ''),
                  child: const Text('清空', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(2),
                ),
                child: SelectableText(
                  _receivedText,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        RheinmetallCard(
          title: '发送文本 / 文件（已发现 ${_peers.length} 台设备）',
          children: [
            TextField(
              controller: _sendTextCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: '输入要发送的文本，然后点击右侧设备的「发文本」；「发剪贴板」直接发送系统剪贴板。',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _sendFileCtrl,
                    decoration: const InputDecoration(
                      hintText: '文件路径（用于「发文件」）',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: _pickSendFilePath,
                  icon: const Icon(Icons.folder_open_rounded, size: 15),
                  label: const Text('选择文件', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_peers.isEmpty)
              Text(
                '暂未发现附近设备。请确认局域网内其他设备已打开 ZIME 或官方 LocalSend（同一 Wi-Fi，放行 UDP 53317）。',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              )
            else
              for (final p in _peers)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            p.deviceType == 'desktop'
                                ? Icons.computer
                                : Icons.smartphone,
                            size: 18,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.alias,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${p.ip}:${p.port} · ${p.protocol.toUpperCase()} · ${p.deviceModel}',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          OutlinedButton(
                            onPressed: () => _sendClipboardTo(p),
                            child: const Text(
                              '发剪贴板',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () => _sendFileTo(p),
                            child: const Text(
                              '发文件',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          FilledButton(
                            onPressed: () => _sendTypedTo(p),
                            child: const Text(
                              '发文本',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        ),
        if (logs.isNotEmpty) ...[
          const SizedBox(height: 20),
          RheinmetallCard(
            title: '传输日志（最近 ${logs.length} 条）',
            children: [
              for (final entry in logs.take(12))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(
                    entry.message,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      height: 1.45,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _sendClipboardTo(DiscoveredLocalSendPeer peer) async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clip?.text?.trim() ?? '';
    if (text.isEmpty) {
      setState(() => _localSendFeedback = '当前剪贴板没有文本内容');
      return;
    }
    try {
      final msg = await _localSend.sendText(peer, text);
      if (mounted) setState(() => _localSendFeedback = '✅ $msg');
    } catch (e) {
      if (mounted) setState(() => _localSendFeedback = '❌ $e');
    }
  }

  Future<void> _pickSendFilePath() async {
    final path = await pickLocalFile(title: '选择要发送的文件');
    if (path == null || !mounted) return;
    setState(() => _sendFileCtrl.text = path);
  }

  Future<void> _sendFileTo(DiscoveredLocalSendPeer peer) async {
    final path = _sendFileCtrl.text.trim();
    if (path.isEmpty) {
      setState(() => _localSendFeedback = '请先选择或填写要发送的文件路径');
      return;
    }
    try {
      final msg = await _localSend.sendFile(peer, path);
      if (mounted) setState(() => _localSendFeedback = '✅ $msg');
    } catch (e) {
      if (mounted) setState(() => _localSendFeedback = '❌ $e');
    }
  }

  Future<void> _sendTypedTo(DiscoveredLocalSendPeer peer) async {
    final text = _sendTextCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _localSendFeedback = '请先在输入框中填写要发送的文本');
      return;
    }
    try {
      final msg = await _localSend.sendText(peer, text);
      if (mounted) {
        setState(() {
          _localSendFeedback = '✅ $msg';
          _sendTextCtrl.clear();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _localSendFeedback = '❌ $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 跨端同步
  // ---------------------------------------------------------------------------

  Future<void> _refreshNativeSyncStatus() async {
    final control = _zimeControl;
    if (control == null) return;
    try {
      final resp = await control.request(
        'webdav.status',
        timeout: const Duration(seconds: 4),
      );
      if (!mounted) return;
      _applyNativeSyncStatus(resp['status']);
    } catch (_) {}
  }

  void _applyNativeSyncStatus(Object? raw) {
    if (!mounted || raw is! Map) return;
    final map = Map<String, dynamic>.from(raw);
    Set<String> ids(String key) => (map[key] as List?)?.whereType<String>().toSet() ?? {};
    final meshSnapshot = ['meshOwner','meshGrants','meshPaused','meshMuted','meshOnline'].map((k)=>map[k]).join('|');
    final rawRole = map['deviceRole'];
    final rawLastHub = map['lastHubName'];
    final rawChangedAt = map['roleChangedAt'];
    final kickedDevices = <String>[];
    final kickedRaw = map['kickedDevices'];
    if (kickedRaw is List) {
      for (final item in kickedRaw) {
        if (item is String && item.isNotEmpty) kickedDevices.add(item);
      }
    }
    final followers = SyncFollowerInfo.listFrom(map['followers']);
    final role = rawRole == 'hub' || rawRole == 'follower'
        ? rawRole as String
        : null;
    final lastHubName = rawLastHub is String ? rawLastHub : '';
    final rawAsrCompatibility = map['asrCompatibility'];
    final asrCompatibility = rawAsrCompatibility is String
        ? rawAsrCompatibility
        : '';
    final changedAt = rawChangedAt is num ? rawChangedAt.toInt() : 0;
    final kicked = map['kicked'] == true;
    final roleChanged = role != null && !_syncRoleEdited && _syncRole != role;
    final changed =
        meshSnapshot != _meshSnapshot ||
        roleChanged ||
        _syncLastHubName != lastHubName ||
        _syncAsrCompatibility != asrCompatibility ||
        _syncRoleChangedAt != changedAt ||
        _syncKicked != kicked ||
        !_sameFollowers(_syncFollowers, followers) ||
        _syncKickedDevices.length != kickedDevices.length ||
        !_syncKickedDevices.every(kickedDevices.contains);
    if (roleChanged) {
      widget.settings.syncDeviceRole = role;
      widget.settings.save(_userDir);
    }
    if (!changed) return;
    setState(() {
      if (roleChanged) _syncRole = role;
      _syncLastHubName = lastHubName;
      _syncAsrCompatibility = asrCompatibility;
      _syncRoleChangedAt = changedAt;
      _syncKicked = kicked;
      _meshSnapshot = meshSnapshot;
      _meshOwner = map['meshOwner'] as String? ?? '';
      _meshGrants = ids('meshGrants');
      _meshPaused = ids('meshPaused');
      _meshMuted = ids('meshMuted');
      _meshOnline = ids('meshOnline');
      _syncFollowers = followers;
      _syncKickedDevices = kickedDevices;
    });
  }

  bool _sameFollowers(List<SyncFollowerInfo> a, List<SyncFollowerInfo> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].name != b[i].name ||
          a[i].platform != b[i].platform ||
          a[i].lastSeen != b[i].lastSeen) {
        return false;
      }
    }
    return true;
  }

  Future<bool> _applySyncRoleChange() async {
    if (!_syncRoleEdited) return true;
    final control = _zimeControl;
    if (control != null) {
      try {
        final resp = await control.request(
          'sync.setRole',
          fields: {'role': _syncRole},
          timeout: const Duration(seconds: 6),
        );
        if (mounted) _applyNativeSyncStatus(resp['status']);
        _syncRoleEdited = false;
        return true;
      } catch (_) {}
    }
    if (_native.isSupported) {
      final roleOk = _native.writeString('zime.sync.deviceRole', _syncRole);
      final stampOk = _native.writeInt(
        'zime.sync.roleChangedAt',
        DateTime.now().millisecondsSinceEpoch,
      );
      _native.writeBool('zime.sync.kicked', false);
      if (roleOk && stampOk) {
        _syncRoleEdited = false;
        return true;
      }
      return false;
    }
    _syncRoleEdited = false;
    return true;
  }

  Future<void> _kickSyncFollower(SyncFollowerInfo follower) async {
    final control = _zimeControl;
    if (control == null) {
      setState(() {
        _syncFeedbackOk = false;
        _syncFeedback = '当前未连接 ZIME 主进程，无法移出从节点';
      });
      return;
    }
    try {
      final resp = await control.request(
        'sync.kickFollower',
        fields: {'id': follower.id},
        timeout: const Duration(seconds: 6),
      );
      if (!mounted) return;
      _applyNativeSyncStatus(resp['status']);
      setState(() {
        _syncFeedbackOk = true;
        _syncFeedback = '已将「${follower.name}」移出同步，下次同步起生效';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _syncFeedbackOk = false;
        _syncFeedback = '移出从节点失败：$e';
      });
    }
  }

  Future<void> _unkickSyncFollower(String id) async {
    final control = _zimeControl;
    if (control == null) {
      setState(() {
        _syncFeedbackOk = false;
        _syncFeedback = '当前未连接 ZIME 主进程，无法恢复设备';
      });
      return;
    }
    try {
      final resp = await control.request(
        'sync.unkickFollower',
        fields: {'id': id},
        timeout: const Duration(seconds: 6),
      );
      if (!mounted) return;
      _applyNativeSyncStatus(resp['status']);
      setState(() {
        _syncFeedbackOk = true;
        _syncFeedback = '已恢复 $id 的同步资格，重新同步后生效';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _syncFeedbackOk = false;
        _syncFeedback = '恢复设备失败：$e';
      });
    }
  }

  Future<void> _clearSyncKicked() async {
    final control = _zimeControl;
    if (control == null) return;
    try {
      final resp = await control.request(
        'sync.clearKicked',
        timeout: const Duration(seconds: 6),
      );
      if (!mounted) return;
      _applyNativeSyncStatus(resp['status']);
    } catch (_) {}
  }

  Future<void> _recheckSyncNow() async {
    if (_syncBusy) return;
    await _persistWebDavSettings(showFeedback: false);
    if (!mounted) return;
    final control = _zimeControl;
    if (control == null) {
      await _runWebDavSync();
      return;
    }
    setState(() {
      _syncBusy = true;
      _syncFeedback = '';
    });
    try {
      final resp = await control.request(
        'webdav.sync',
        timeout: const Duration(seconds: 330),
      );
      if (!mounted) return;
      final ok = resp['success'] == true;
      _applyNativeSyncStatus(resp['status']);
      setState(() {
        _syncBusy = false;
        _syncFeedbackOk = ok;
        _syncFeedback =
            (resp['message'] ?? (ok ? 'WebDAV 同步完成' : 'WebDAV 同步失败'))
                .toString();
      });
      _loadData();
      if (_native.isSupported) {
        _nativePrefs = _native.readAllSync(_nativePrefKeys);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _syncBusy = false;
        _syncFeedbackOk = false;
        _syncFeedback = '同步检查失败：$e';
      });
    }
  }

  Future<void> _switchNodeRole(String nextRole) async {
    if (nextRole != 'hub' && nextRole != 'follower') return;
    if (_syncRole == nextRole && !_syncRoleEdited) return;
    setState(() {
      _syncRole = nextRole;
      _syncRoleEdited = true;
      _syncKicked = false;
    });
    widget.settings.syncDeviceRole = nextRole;
    widget.settings.save(_userDir);
    final ok = await _applySyncRoleChange();
    unawaited(_localSend.scanNearby());
    if (!mounted) return;
    setState(() {
      _syncFeedbackOk = ok;
      _syncFeedback = ok
          ? (nextRole == 'hub'
              ? '本机已切换为主节点（根服务器），并已向局域网广播角色更新'
              : '本机已切换为从节点（跟随主节点），并已向局域网广播角色更新')
          : '节点角色已写入本机配置，但同步到主进程失败';
    });
  }

  Future<void> _meshCommand(String action, String id) async {
    try {
      if(Platform.isWindows){
        final host=_windowsHost;
        if(host.command(host.host,action,id)==null)throw StateError('节点权限已改变');
        if(action=='leave'){
          _clipboardSyncEnabled=false;
          _native.writeBool('zime.sync.enabled',false);
          await _applyClipboardSyncServer();
        }
        return;
      }
      final control = _zimeControl;
      if (control == null) throw StateError('未连接 Mac 输入法');
      final response = await control.request('sync.mesh', fields: {'action': action, 'id': id});
      if (!mounted) return;
      if (response['ok'] == false) throw StateError(response['error'].toString());
      _applyNativeSyncStatus(response['status']);
      if (action == 'leave') {
        _disconnectPairedLanPeer();
        setState(() => _clipboardSyncEnabled = false);
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('操作失败：$error')));
    }
  }

  Widget _meshMenu(SyncFollowerInfo f) => MeshMemberMenu(
    id: f.id, name: f.name, paused: _meshPaused.contains(f.id), command: _meshCommand,
  );

  Widget _buildNodeRoleCard(ColorScheme cs) {
    final peer=_lanPeerClient;
    if(Platform.isWindows&&peer!=null&&peer.managed)return _windowsMeshCard(peer);
    final isHub = _meshGrants.isNotEmpty ? _meshOwner.isEmpty : _syncRole == 'hub';
    final members = _syncFollowers.where((f) => _meshGrants.contains(f.id)).toList();
    final me = widget.settings.syncDeviceId;
    final description = isHub
        ? '根服务器全局唯一。本机作为根服务器时，短语、固定与屏蔽名单、细胞词库与英文开关以本机为准，同步后整表覆盖所有从节点；若其他设备被设为根服务器，本机同步时会自动降为从节点。'
        : '根服务器全局唯一。同步时以主节点词库配置整表覆盖本机；若本机被设为根服务器，其他根节点会在同步后自动降为从节点。';
    return RheinmetallCard(
      title: '根服务器与从节点',
      code: 'MODULE // AUTHORITY',
      trailing: RheinmetallStatusTag(
        label: _syncKicked
            ? '被移出同步'
            : isHub
            ? '根服务器'
            : '从节点',
      ),
      children: [
        Text(
          '${widget.settings.syncDeviceId} · '
          '${isHub ? '已登记 ${_syncFollowers.length} 个从节点' : (_syncLastHubName.trim().isNotEmpty ? '当前主节点：${_syncLastHubName.trim()}' : '尚未发现主节点')}',
          style: TextStyle(fontFamily: 'monospace', fontSize: 11.5),
        ),
        const SizedBox(height: 10),
        if (_meshGrants.isNotEmpty) ...[
          MeshTopology(
            nodes: [
              for (final f in members)
                (
                  name: f.id == _meshOwner ? '${f.name} · 主节点' : f.name,
                  mobile: f.platform.toLowerCase() == 'android',
                  link: _meshPaused.contains(f.id) || _meshPaused.contains(me)
                      ? MeshLink.paused
                      : !_meshOnline.contains(f.id) ? MeshLink.offline
                      : _meshMuted.contains(f.id) || _meshMuted.contains(me)
                      ? MeshLink.muted : MeshLink.direct,
                ),
            ],
            actionFor: isHub ? (i) => _meshMenu(members[i]) : null,
          ),
          if (!isHub)
            MeshSelfActions(paused: _meshPaused.contains(me), muted: _meshMuted.contains(me), host: true, command: _meshCommand)
          else
            const Text('局域网设备独立授权 · WebDAV 和手动快传独立运行',style:TextStyle(fontSize:12)),
        ] else
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '尚未授权局域网设备。在下方局域网配对批准后，可直接在拓扑中暂停、恢复、移交主节点或移出设备。',
              style: TextStyle(fontSize: 12, color: cs.onSurface),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          _meshGrants.isNotEmpty ? (isHub ? '通过设备菜单暂停同步、移交管理权或移出设备。' : '主节点可暂停本机。管理权移交回本机后可批准新设备。') : description,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.4,
            color: cs.onSurfaceVariant,
          ),
        ),
        if (!_syncKicked && _syncAsrCompatibility.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            _syncAsrCompatibility,
            key: const ValueKey('mac-sync-asr-compatibility'),
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ],
        if (_syncKicked) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('mac-sync-kicked-banner'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: cs.error.withValues(alpha: 0.45),
                width: 0.7,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.block_rounded, size: 16, color: cs.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _syncLastHubName.trim().isNotEmpty
                        ? '本机已被主节点「${_syncLastHubName.trim()}」移出同步，自动同步已暂停，词库不会再被覆盖。请让主节点恢复本机后重新检查同步。'
                        : '本机已被主节点移出同步，自动同步已暂停，词库不会再被覆盖。请让主节点恢复本机后重新检查同步。',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: cs.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const ValueKey('mac-sync-recheck'),
                onPressed: _syncBusy ? null : _recheckSyncNow,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('重新检查同步', style: TextStyle(fontSize: 12)),
              ),
              OutlinedButton(
                key: const ValueKey('mac-sync-clear-kicked'),
                onPressed: _clearSyncKicked,
                child: const Text('清除提示', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
        if (isHub) ...[
          const SizedBox(height: 12),
          Text(
            '从节点（${_syncFollowers.length}）',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          if (_syncFollowers.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '暂无已同步的从节点。其他设备完成一次同步后会出现在这里。',
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            )
          else
            for (final follower in _syncFollowers)
              _buildFollowerRow(cs, follower),
        ],
        if (_syncKickedDevices.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            '已移出同步的设备（${_syncKickedDevices.length}）',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          for (final id in _syncKickedDevices) _buildKickedDeviceRow(cs, id),
        ],
      ],
    );
  }

  Widget _buildFollowerRow(ColorScheme cs, SyncFollowerInfo follower) {
    final known = follower;
    final platform = _syncPlatformLabel(known.platform);
    final seen = _formatFollowerSeen(known.lastSeen);
    final meta = [if (platform.isNotEmpty) platform, if (Platform.isMacOS && !_meshGrants.contains(known.id)) '局域网需重新配对', '最近同步 $seen'].join(' · ');
    return Container(
      key: ValueKey('mac-follower-row-${known.id}'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.65),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.devices_rounded, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  known.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${known.id} · $meta',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (_meshGrants.contains(known.id)) _meshMenu(known) else
          OutlinedButton(
            key: ValueKey('mac-kick-follower-${known.id}'),
            onPressed: () => _kickSyncFollower(known),
            style: OutlinedButton.styleFrom(
              foregroundColor: cs.error,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 30),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('移出', style: TextStyle(fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildKickedDeviceRow(ColorScheme cs, String id) {
    SyncFollowerInfo? known;
    for (final follower in _syncFollowers) {
      if (follower.id == id) {
        known = follower;
        break;
      }
    }
    return Container(
      key: ValueKey('mac-kicked-row-$id'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.65),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.block_rounded, size: 16, color: cs.error),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  known?.name ?? id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: ValueKey('mac-unkick-follower-$id'),
            onPressed: () => _unkickSyncFollower(id),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 30),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('恢复', style: TextStyle(fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  String _syncPlatformLabel(String platform) {
    switch (platform.toLowerCase()) {
      case 'macos':
      case 'mac':
        return 'macOS';
      case 'windows':
        return 'Windows';
      case 'android':
        return 'Android';
      case 'ios':
        return 'iOS';
      case 'linux':
        return 'Linux';
      default:
        return platform;
    }
  }

  String _formatFollowerSeen(int milliseconds) {
    if (milliseconds <= 0) return '尚未上报';
    final time = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
  }

  Widget _buildSyncTab(ColorScheme cs) {
    final overview = _sync;
    final roleDropdown = RheinmetallDropdown<String>(
      value: _syncRole,
      label: '节点角色',
      items: const [
        RheinmetallDropdownItem(value: 'hub', label: '主节点（hub：发布词库/AI 配置）'),
        RheinmetallDropdownItem(
          value: 'follower',
          label: '跟随节点（follower：遵循主节点）',
        ),
      ],
      onChanged: (v) => unawaited(_switchNodeRole(v)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      children: [
        RheinmetallCard(
          title: '多端同步协议 v2（根服务器 / 跟随节点 + WebDAV E2EE）',
          trailing: OutlinedButton(
            onPressed: () => setState(() {
              _sync = inspectSyncWorkspace(_userDir);
              _syncConfigRevision = _readNativeInt(
                'zime.sync.configRevision',
                _syncConfigRevision,
              );
            }),
            child: const Text('重新扫描', style: TextStyle(fontSize: 12)),
          ),
          children: [
            _kvRow(cs, '协议结构', 'sync/hub_config.json + sync/devices/<id>.json'),
            _kvRow(
              cs,
              '传输安全',
              'AES-256-GCM (ZIMEENC1) + RFC 1952 Gzip + ETag 304',
            ),
            _kvRow(cs, '本机设备 ID', widget.settings.syncDeviceId),
            _kvRow(cs, '本机数据目录', _userDir),
            _kvRow(
              cs,
              '同步工作区',
              overview.exists ? overview.syncDir : '${overview.syncDir}（尚未创建）',
            ),
            const SizedBox(height: 14),
            if (!Platform.isMacOS && !Platform.isWindows) Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Text(
                      '安全配对码（Rust 生成）：$_activePairingCode',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: _regeneratePairingCode,
                  child: const Text('重新生成'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),
        _buildNodeRoleCard(cs),
        const SizedBox(height: 20),
        _buildNearbyLanPairingCard(cs),
        const SizedBox(height: 20),
        if (_showFallbackQr) ...[
        RheinmetallCard(
          title: '备用二维码配对（受限网络兜底）',
          code: 'MODULE // QR FALLBACK',
          children: [
            Builder(
              builder: (context) {
                final serverUrl = 'http://$_clipboardLanIP:$_clipboardSyncPort';
                final pairingCode = _activePairingCode;
                final payload = buildLanSyncQrPayload(
                  url: serverUrl,
                  code: pairingCode,
                );
                final qr = payload == null
                    ? Container(
                        width: 164,
                        height: 164,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: cs.surfaceContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '配对码未就绪',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: QrImageView(
                          data: payload,
                          key: const ValueKey('lan-sync-qr'),
                          size: 160,
                          padding: EdgeInsets.zero,
                          backgroundColor: Colors.white,
                          errorCorrectionLevel: QrErrorCorrectLevel.M,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Colors.black,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Colors.black,
                          ),
                          semanticsLabel: '扫码同步二维码',
                        ),
                      );
                Future<void> copyValue(String value, String label) async {
                  await Clipboard.setData(ClipboardData(text: value));
                  if (!mounted) return;
                  setState(() {
                    _syncFeedbackOk = true;
                    _syncFeedback = '已复制$label到剪贴板';
                  });
                }

                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '手机端打开 ZIME → 跨端同步 → 扫码连接，对准此二维码即可自动填入地址、配对码并开启同步。',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        SizedBox(
                          width: 60,
                          child: Text(
                            '电脑地址',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Expanded(
                          child: SelectableText(
                            serverUrl,
                            maxLines: 1,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => copyValue(serverUrl, '电脑地址'),
                          child: const Text(
                            '复制',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        SizedBox(
                          width: 60,
                          child: Text(
                            '配对码',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Expanded(
                          child: SelectableText(
                            pairingCode,
                            maxLines: 1,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => copyValue(pairingCode, '配对码'),
                          child: const Text(
                            '复制',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        TextButton(
                          onPressed: _regeneratePairingCode,
                          child: const Text(
                            '重置',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    if (!_clipboardSyncEnabled)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '同步服务当前未启用：请在下方开启「局域网剪贴板同步」并点击「保存并应用」。',
                          style: TextStyle(fontSize: 11, color: cs.error),
                        ),
                      ),
                    if (_clipboardLanIP == '127.0.0.1')
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '未检测到局域网 IP：请确认已连接 Wi-Fi，并点击下方「刷新本机 IP」后重新扫码。',
                          style: TextStyle(fontSize: 11, color: cs.error),
                        ),
                      ),
                  ],
                );

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final horizontal = constraints.maxWidth >= 540;
                    if (horizontal) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          qr,
                          const SizedBox(width: 18),
                          Expanded(child: details),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(child: qr),
                        const SizedBox(height: 20),
                        details,
                      ],
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 14),
            Text(
              '说明：两台设备需连接同一 Wi-Fi；HTTP 明文协议仅用于可信局域网，手机端自动使用用户名 zime 与上方配对码。',
              style: TextStyle(
                fontSize: 11,
                color: cs.onSurfaceVariant.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        ],
        RheinmetallCard(
          title: '局域网剪贴板同步（兼容 Mac / Windows / Android ZIME）',
          trailing: Material(
            type: MaterialType.transparency,
            child: RheinmetallSwitch(
              value: _clipboardSyncEnabled,
              onChanged: (v) => setState(() => _clipboardSyncEnabled = v),
            ),
          ),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.65),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: _clipboardSyncEnabled
                          ? cs.primary
                          : cs.onSurfaceVariant.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '服务状态：${_clipboardSyncEnabled ? (Platform.isMacOS ? '已启用（保存后由原生 ZIME 启动/刷新）' : '已启用${_clipboardServerStatus.isEmpty ? '' : '（$_clipboardServerStatus）'}') : '未启用'}',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final addressBox = Container(
                  width: double.infinity,
                  height: 46,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    '电脑地址：http://$_clipboardLanIP:$_clipboardSyncPort',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                    ),
                  ),
                );
                final buttonStyle = OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                );
                final copyButton = OutlinedButton(
                  style: buttonStyle,
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: 'http://$_clipboardLanIP:$_clipboardSyncPort',
                      ),
                    );
                    if (mounted) {
                      setState(() {
                        _syncFeedbackOk = true;
                        _syncFeedback = '已复制电脑地址到剪贴板';
                      });
                    }
                  },
                  child: const Text('复制地址', style: TextStyle(fontSize: 12)),
                );
                final refreshButton = OutlinedButton(
                  style: buttonStyle,
                  onPressed: _refreshLanIP,
                  child: const Text('刷新本机 IP', style: TextStyle(fontSize: 12)),
                );
                final portField = SizedBox(
                  width: 128,
                  child: TextField(
                    controller: _clipboardPortCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                    ),
                    decoration: InputDecoration(
                      prefixText: '端口 ',
                      prefixStyle: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                      hintText: '18740',
                    ),
                  ),
                );
                if (constraints.maxWidth >= 660) {
                  return Row(
                    children: [
                      Expanded(child: addressBox),
                      const SizedBox(width: 10),
                      copyButton,
                      const SizedBox(width: 10),
                      refreshButton,
                      const SizedBox(width: 10),
                      portField,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    addressBox,
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [copyButton, refreshButton, portField],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Material(
              type: MaterialType.transparency,
              child: RheinmetallSwitchTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                title: const Text(
                  '允许手机拉取电脑剪贴板（电脑 → 手机）',
                  style: TextStyle(fontSize: 12.5),
                ),
                value: _clipboardAllowSend,
                onChanged: (v) => setState(() => _clipboardAllowSend = v),
              ),
            ),
            Divider(
              height: 1,
              thickness: 0.6,
              color: cs.outlineVariant.withValues(alpha: 0.45),
            ),
            Material(
              type: MaterialType.transparency,
              child: RheinmetallSwitchTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                title: const Text(
                  '允许手机推送到电脑剪贴板（手机 → 电脑）',
                  style: TextStyle(fontSize: 12.5),
                ),
                value: _clipboardAllowReceive,
                onChanged: (v) => setState(() => _clipboardAllowReceive = v),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saveClipboardSyncSettings,
              child: const Text('保存并应用', style: TextStyle(fontSize: 12)),
            ),
            _actionNote('HTTP 明文协议仅用于可信局域网；手机端自动使用用户名 zime 与上方配对码。'),
          ],
        ),
        const SizedBox(height: 20),
        _buildClipboardHistoryCard(cs),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: 'WebDAV 云端同步配置',
          trailing: Material(
            type: MaterialType.transparency,
            child: RheinmetallSwitch(
              value: _webdavEnabled,
              onChanged: (v) => setState(() => _webdavEnabled = v),
            ),
          ),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: _syncBusy
                      ? null
                      : () {
                          _saveWebDavSettings();
                        },
                  child: const Text('保存配置', style: TextStyle(fontSize: 12)),
                ),
                OutlinedButton(
                  onPressed: _syncBusy ? null : _testWebDav,
                  child: const Text('测试连接', style: TextStyle(fontSize: 12)),
                ),
                FilledButton.icon(
                  onPressed: _syncBusy ? null : _runWebDavSync,
                  icon: _syncBusy
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded, size: 15),
                  label: Text(
                    _syncBusy ? '同步中…' : '立即同步',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _webdavUrlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'WebDAV 服务器地址',
                      hintText: 'https://dav.jianguoyun.com/dav/',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _webdavFolderCtrl,
                    decoration: const InputDecoration(
                      labelText: '远程目录',
                      hintText: 'ZIME',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _webdavUserCtrl,
                    decoration: const InputDecoration(labelText: '账号 / 邮箱'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _webdavPasswordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '应用密码',
                      hintText: '坚果云使用第三方应用密码',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _webdavPassCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '同步加密口令（可选，端到端 AES-256-GCM）',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _syncDeviceNameCtrl,
                    decoration: const InputDecoration(labelText: '本机设备名称'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: (_meshGrants.isNotEmpty || _lanPeerClient?.managed == true)
                      ? Text(
                          _syncRole == 'hub' ? '节点角色 · 主节点' : '节点角色 · 从节点',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        )
                      : roleDropdown,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Text(
                      '配置版本 rev $_syncConfigRevision · 启用状态：${_webdavEnabled ? '已启用' : '未启用'}\n设备 ID：${widget.settings.syncDeviceId}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '同步前会先保存配置到控制台 JSON 与${Platform.isMacOS ? ' macOS 原生偏好（com.ziven.inputmethod.ZIME）' : '本机配置文件（${_native.storagePath}）'}。根服务器唯一：主节点上传 hub_config（含完整词库配置、从节点与移出名单）并覆盖从节点；从节点拉取 hub_config 整表覆盖本机词库与 AI/语音配置。若其他设备被设为根服务器，本机同步时会自动降为从节点。${Platform.isMacOS ? '原生偏好需重启 ZIME 生效。' : '本机配置由 Hub 与本机后端共享读取。'}',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
            if (_syncFeedback.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _syncFeedback,
                  style: TextStyle(
                    fontSize: 12,
                    color: _syncFeedbackOk ? cs.primary : cs.error,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: '同步节点目录（${overview.nodes.length} 个节点）',
          children: [
            if (overview.error != null)
              Text(
                '扫描失败：${overview.error}',
                style: TextStyle(fontSize: 12, color: cs.error),
              ),
            if (!overview.exists)
              Text(
                '同步工作区尚未创建。完成一次 WebDAV 同步后会生成节点快照目录。',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              )
            else if (overview.nodes.isEmpty)
              Text(
                '同步工作区为空',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              )
            else
              for (final node in overview.nodes)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        node.isPeer
                            ? Icons.phone_android_rounded
                            : Icons.folder_shared_rounded,
                        size: 17,
                        color: node.isPeer ? cs.onSurfaceVariant : cs.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    node.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (node.isLocal) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cs.primary.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                    child: Text(
                                      '本机',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: cs.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${node.fileCount} 个文件 · ${formatBytes(node.totalBytes)} · 更新于 ${_formatDateTime(node.latestModified)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            if (node.files.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                node.files.join('、'),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (!node.isLocal) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: '删除此历史节点目录',
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 17,
                            color: cs.onSurfaceVariant,
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('删除同步节点目录'),
                                content: Text(
                                  '确定删除历史节点「${node.name}」吗？\n\n将同时删除此节点快照目录及其在「输入统计」中的对端统计文件（已合并进本机词库的词频不会丢失）。',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(ctx).pop(false),
                                    child: const Text('取消'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.of(ctx).pop(true),
                                    child: const Text('删除'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true || !mounted) return;
                            final err = deleteSyncNodeDirectory(
                              _userDir,
                              node.name,
                            );
                            if (err != null) {
                              setState(() {
                                _syncFeedback = err;
                                _syncFeedbackOk = false;
                              });
                            } else {
                              _reloadData();
                              setState(() {
                                _syncFeedback = '已删除旧节点目录及对应统计：${node.name}';
                                _syncFeedbackOk = true;
                              });
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
          ],
        ),
      ],
    );
  }

  WebDavConfig _currentWebDavConfig() => WebDavConfig(
    url: _webdavUrlCtrl.text.trim(),
    user: _webdavUserCtrl.text.trim(),
    password: _webdavPasswordCtrl.text.trim(),
    folder: _webdavFolderCtrl.text.trim(),
    passphrase: _webdavPassCtrl.text.trim(),
    deviceId: widget.settings.syncDeviceId,
    deviceName: _syncDeviceNameCtrl.text.trim().isEmpty
        ? widget.settings.syncDeviceName
        : _syncDeviceNameCtrl.text.trim(),
    deviceRole: _syncRole,
    configRevision: _syncConfigRevision,
  );

  Future<void> _persistWebDavSettings({bool showFeedback = true}) async {
    final roleApplied = await _applySyncRoleChange();
    if (!mounted) return;
    final name = _syncDeviceNameCtrl.text.trim();
    widget.settings
      ..webdavUrl = _webdavUrlCtrl.text.trim()
      ..webdavUser = _webdavUserCtrl.text.trim()
      ..webdavPassword = _webdavPasswordCtrl.text.trim()
      ..webdavFolder = _webdavFolderCtrl.text.trim().isEmpty
          ? 'ZIME'
          : _webdavFolderCtrl.text.trim()
      ..webdavPassphrase = _webdavPassCtrl.text.trim()
      ..webdavEnabled = _webdavEnabled
      ..syncDeviceName = name.isEmpty ? widget.settings.syncDeviceName : name
      ..syncDeviceRole = _syncRole;
    final jsonOk = widget.settings.save(_userDir);
    var nativeOk = roleApplied;
    if (_native.isSupported) {
      nativeOk =
          roleApplied &&
          _native.writeBool('zime.webdav.enabled', _webdavEnabled) &&
          _native.writeString('zime.webdav.url', widget.settings.webdavUrl) &&
          _native.writeString('zime.webdav.user', widget.settings.webdavUser) &&
          _native.writeString(
            'zime.webdav.password',
            widget.settings.webdavPassword,
          ) &&
          _native.writeString(
            'zime.webdav.folder',
            widget.settings.webdavFolder,
          ) &&
          _native.writeString(
            'zime.webdav.passphrase',
            widget.settings.webdavPassphrase,
          ) &&
          _native.writeString(
            'zime.sync.deviceId',
            widget.settings.syncDeviceId,
          ) &&
          _native.writeString(
            'zime.sync.deviceName',
            widget.settings.syncDeviceName,
          ) &&
          _native.writeString('zime.sync.deviceRole', _syncRole) &&
          _native.writeString(
            'zime.sync.pairingCode',
            widget.settings.syncPairingCode,
          );
    }
    if (jsonOk && nativeOk && _native.isSupported) {
      unawaited(_applyNativeSyncConfig());
    }
    if (showFeedback) {
      setState(() {
        _syncFeedbackOk = jsonOk && nativeOk;
        _syncFeedback = jsonOk
            ? (_native.isSupported
                  ? (nativeOk
                        ? '配置已保存到控制台 JSON 并写回$_prefsTargetDesc（zime.webdav.* / zime.sync.*）'
                        : roleApplied
                        ? '配置已保存到控制台 JSON，但部分本机配置写入失败'
                        : '节点角色切换失败，请确认 ZIME 主进程已运行后重试')
                  : '配置已保存到控制台 JSON（当前平台不支持写回本机配置）')
            : '配置保存失败：无法写入控制台设置文件';
      });
    }
  }

  Future<void> _saveWebDavSettings() async {
    await _persistWebDavSettings();
  }

  void _saveClipboardSyncSettings() {
    final port = int.tryParse(_clipboardPortCtrl.text.trim());
    if (port == null || port < 1024 || port > 65535) {
      setState(() {
        _syncFeedbackOk = false;
        _syncFeedback = '端口需为 1024–65535 之间的整数';
      });
      return;
    }
    _clipboardSyncPort = port;
    _clipboardPortCtrl.text = port.toString();
    if (!_native.isSupported) {
      setState(() {
        _syncFeedbackOk = false;
        _syncFeedback = '当前平台不支持写入本机剪贴板同步配置';
      });
      return;
    }
    final results = <bool>[
      _native.writeBool('zime.sync.enabled', _clipboardSyncEnabled),
      _native.writeInt('zime.sync.port', _clipboardSyncPort),
      _native.writeBool('zime.sync.allowSend', _clipboardAllowSend),
      _native.writeBool('zime.sync.allowReceive', _clipboardAllowReceive),
      _native.writeString(
        'zime.sync.pairingCode',
        widget.settings.syncPairingCode,
      ),
    ];
    final ok = results.every((e) => e);
    if (ok) {
      unawaited(_applyNativeSyncConfig());
      _nativePrefs = _native.readAllSync(_nativePrefKeys);
    }
    unawaited(_applyClipboardSyncServer());
    setState(() {
      _syncFeedbackOk = ok;
      _syncFeedback = ok
          ? '局域网剪贴板同步配置已写入$_prefsStoreName，供本机后端读取$_notifyNativeSuffix'
          : '部分剪贴板同步配置写入失败（成功 ${results.where((e) => e).length}/${results.length}）';
    });
  }

  void _regeneratePairingCode() {
    final code = _rust.generatePairingCode(length: 24);
    widget.settings.syncPairingCode = code;
    final jsonOk = widget.settings.save(_userDir);
    final nativeOk =
        !_native.isSupported ||
        _native.writeString('zime.sync.pairingCode', code);
    if (nativeOk && _native.isSupported) {
      unawaited(_applyNativeSyncConfig());
    }
    unawaited(_applyClipboardSyncServer());
    setState(() {
      _generatedPairingCode = code;
      _syncFeedbackOk = jsonOk && nativeOk;
      _syncFeedback =
          '已重新生成配对码${_native.isSupported ? (nativeOk ? '并写回$_prefsStoreName' : '（本机配置写入失败）') : ''}';
    });
  }

  Future<void> _testWebDav() async {
    await _persistWebDavSettings(showFeedback: false);
    setState(() {
      _syncBusy = true;
      _syncFeedback = '';
    });
    if (_zimeControl != null) {
      try {
        final resp = await _zimeControl!.request(
          'webdav.test',
          timeout: const Duration(seconds: 40),
        );
        if (!mounted) return;
        setState(() {
          _syncBusy = false;
          _syncFeedbackOk = resp['success'] == true;
          _syncFeedback =
              (resp['message'] ??
                      (resp['success'] == true ? 'WebDAV 连接成功' : 'WebDAV 连接失败'))
                  .toString();
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _syncBusy = false;
          _syncFeedbackOk = false;
          _syncFeedback = 'WebDAV 测试失败（ZIME 主进程）：$e';
        });
      }
      return;
    }
    final cfg = _currentWebDavConfig();
    final service = WebDavSyncService(
      userDir: _userDir,
      sharedDataDir: _dicts.sharedDataDir,
      rust: _rust,
      nativePrefs: _native,
    );
    final res = await service.testConnection(cfg);
    if (!mounted) return;
    setState(() {
      _syncBusy = false;
      _syncFeedbackOk = res.ok;
      _syncFeedback = res.message;
    });
  }

  Future<void> _runWebDavSync() async {
    await _persistWebDavSettings(showFeedback: false);
    setState(() {
      _syncBusy = true;
      _syncFeedback = '';
    });
    if (_zimeControl != null) {
      try {
        final resp = await _zimeControl!.request(
          'webdav.sync',
          timeout: const Duration(seconds: 330),
        );
        if (!mounted) return;
        final ok = resp['success'] == true;
        _applyNativeSyncStatus(resp['status']);
        setState(() {
          _syncBusy = false;
          _syncFeedbackOk = ok;
          _syncFeedback =
              (resp['message'] ?? (ok ? 'WebDAV 同步完成' : 'WebDAV 同步失败'))
                  .toString();
          _loadData();
          _syncConfigRevision = _readNativeInt(
            'zime.sync.configRevision',
            _syncConfigRevision,
          );
          if (_native.isSupported) {
            _refreshMultimodalUiFromNativePrefs();
          }
        });
        if (Platform.isWindows) {
          unawaited(_configureVoiceShortcut());
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _syncBusy = false;
          _syncFeedbackOk = false;
          _syncFeedback = 'WebDAV 同步失败（ZIME 主进程）：$e';
        });
      }
      return;
    }
    final cfg = _currentWebDavConfig();
    final service = WebDavSyncService(
      userDir: _userDir,
      sharedDataDir: _dicts.sharedDataDir,
      rust: _rust,
      nativePrefs: _native,
    );
    final res = await service.syncNow(cfg);
    if (!mounted) return;
    setState(() {
      _syncBusy = false;
      _syncFeedbackOk = res.ok;
      _syncFeedback = res.message;
      if (res.configRevision != null) {
        _syncConfigRevision = res.configRevision!;
      }
      _loadData();
      if (_native.isSupported) {
        _refreshMultimodalUiFromNativePrefs();
      }
    });
    if (Platform.isWindows) {
      unawaited(_configureVoiceShortcut());
    }
  }

  // ---------------------------------------------------------------------------
  // 控制台设置
  // ---------------------------------------------------------------------------

  Widget _buildSettingsTab(ColorScheme cs) {
    final candidateSkin = (Platform.isMacOS || Platform.isWindows) ? widget.skin : null;
    final schemaOptions = [..._schemas];
    if (!schemaOptions.any((s) => s.id == _activeSchemaId)) {
      schemaOptions.insert(
        0,
        RimeSchemaOption(id: _activeSchemaId, name: '$_activeSchemaId（未扫描到定义）'),
      );
    }
    return ListView(
      key: const ValueKey('hub-settings-list'),
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      children: [
        RheinmetallCard(
          title: '控制台设置（持久化至 control_center_settings.json）',
          trailing: FilledButton(
            onPressed: _saveSettings,
            child: const Text('保存设置', style: TextStyle(fontSize: 12)),
          ),
          children: [
            Text(
              'LocalSend 本机别名',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _aliasCtrl,
              decoration: const InputDecoration(
                hintText: '如 ZIME Hub / 办公室 Mac',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '文件接收目录',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _downloadDirCtrl,
              decoration: const InputDecoration(
                hintText: '~/Downloads/ZIME-LocalSend',
              ),
            ),
            const SizedBox(height: 12),
            Material(
              type: MaterialType.transparency,
              child: RheinmetallSwitchTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                title: const Text(
                  '自动接收 LocalSend 文本',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  '关闭后仍需握手，但收到的文本不会更新到“最近收到的文本”',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
                value: _autoAcceptText,
                onChanged: (v) => setState(() => _autoAcceptText = v),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: RheinmetallSwitchTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                title: const Text(
                  '收到 LocalSend 文本时自动写入系统剪贴板',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  '开启后收到文本立即自动复制，可直接粘贴到任意应用',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
                value: _autoCopyReceivedText,
                onChanged: (v) => setState(() => _autoCopyReceivedText = v),
              ),
            ),
            if (_settingsFeedback.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _settingsFeedback,
                  style: TextStyle(fontSize: 12, color: cs.primary),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: '桌面与启动',
          children: [
            if (_hubMenuBarOnly case final enabled?)
              Material(
                type: MaterialType.transparency,
                child: RheinmetallSwitchTile(
                  key: const ValueKey('hub-menu-bar-only-switch'),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  title: const Text('显示在菜单栏'),
                  subtitle: const Text('开启时从菜单栏打开 Hub。关闭后图标移到程序坞。'),
                  value: enabled,
                  onChanged: _hubDisplayChanging ? null : _setHubDisplayMode,
                ),
              ),
            Material(
              type: MaterialType.transparency,
              child: RheinmetallSwitchTile(
                key: const ValueKey('desktop-startup-switch'),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                title: const Text(
                  '开机自动启动 ZIME Hub',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  '当前平台：${Platform.operatingSystem} · ${_desktopShell.trayDescription}',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
                value: _startupEnabled,
                onChanged: (v) => unawaited(_setStartupEnabled(v)),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => unawaited(_showHubWindow()),
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: const Text('显示 Hub 窗口', style: TextStyle(fontSize: 12)),
            ),
            _actionNote(
              Platform.isMacOS
                  ? '关闭窗口后继续运行，可按 ${_desktopShell.shortcutLabel} 重新打开'
                  : '${_desktopShell.trayDescription} · 快捷键 ${_desktopShell.shortcutLabel}',
            ),
            const SizedBox(height: 12),
            Text(
              '统一接收目录：${ZimePaths.downloadsDir}（可在上方控制台设置中修改）',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                color: cs.onSurfaceVariant,
              ),
            ),
            if (_desktopFeedback.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _desktopFeedback,
                  style: TextStyle(fontSize: 12, color: cs.primary),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: Platform.isMacOS
              ? 'macOS 原生 ZIME 偏好（写回 com.ziven.inputmethod.ZIME）'
              : Platform.isWindows
              ? 'Windows 原生 ZIME 偏好（即时热重载至 zime_server.exe）'
              : '本机 ZIME 偏好（写回原生配置文件）',
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton(
                  onPressed: _reloadNativePrefs,
                  child: const Text('从原生重载', style: TextStyle(fontSize: 12)),
                ),
                FilledButton(
                  onPressed: _saveNativePreferences,
                  child: Text(
                    '写回${Platform.isMacOS ? '原生偏好' : '本机配置'}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              !_native.isSupported
                  ? '当前平台不支持读取或写入本机配置，仅保存在控制台设置。'
                  : Platform.isMacOS
                  ? '通过 defaults / plutil 读写 macOS 原生 UserDefaults；写入后需重启 ZIME 或重新部署输入法生效。'
                  : Platform.isWindows
                  ? '读写 ${_native.storagePath}，保存后即时通知 Windows 常驻输入服务 zime_server.exe 生效。'
                  : '读写本机配置文件 ${_native.storagePath}，供 Windows/Linux 后端读取；写入后需重启 ZIME 或本机输入法后端生效。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            Text(
              '输入方案与 Rime 维护',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: RheinmetallDropdown<String>(
                    key: ValueKey('schema-$_activeSchemaId'),
                    value: _activeSchemaId,
                    label: '当前输入方案',
                    menuMaxHeight: 360,
                    items: [
                      for (final s in schemaOptions)
                        RheinmetallDropdownItem(
                          value: s.id,
                          label: s.name,
                          code: s.id,
                        ),
                    ],
                    onChanged: (v) => setState(() => _activeSchemaId = v),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _schemas = loadRimeSchemas(
                        sharedDataDir: ZimePaths.resolveSharedDataDir(),
                        userDataDir: _userDir,
                      );
                      _nativeFeedback = '已重新扫描 ${_schemas.length} 个 Rime 方案';
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 15),
                  label: const Text('扫描方案', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: _redeployRime,
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                  label: const Text(
                    '重新部署 Rime',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _openUserDirectory,
                  icon: const Icon(Icons.folder_open_rounded, size: 15),
                  label: const Text('打开配置目录', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (_deployMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _deployMessage,
                  style: TextStyle(fontSize: 12, color: cs.primary),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              '候选窗与输入行为',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
            if (candidateSkin != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.8),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.palette_outlined, size: 15, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '当前由皮肤「${candidateSkin.name}」接管外观'
                        '${candidateSkin.floating ? '与悬浮拼音' : ''}'
                        '${candidateSkin.orientation != null ? '及排列方向' : ''}'
                        '，置灰项在恢复默认或调整皮肤选项后生效。',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (widget.onAppearance != null)
                      TextButton(
                        onPressed: _showAppearance,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text('调整皮肤', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: RheinmetallDropdown<String>(
                    key: ValueKey(
                      'orientation-${candidateSkin?.orientation ?? _nativeOrientation}',
                    ),
                    value: candidateSkin?.orientation ?? _nativeOrientation,
                    label: candidateSkin?.orientation != null
                        ? '候选方向（皮肤锁定）'
                        : '候选方向',
                    items: const [
                      RheinmetallDropdownItem(value: 'horizontal', label: '横排'),
                      RheinmetallDropdownItem(value: 'vertical', label: '竖排'),
                    ],
                    onChanged: candidateSkin?.orientation != null
                        ? null
                        : (v) => setState(() => _nativeOrientation = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RheinmetallDropdown<String>(
                    value: _nativeTheme,
                    label: candidateSkin == null ? '候选主题' : '默认候选主题（皮肤接管）',
                    items: const [
                      RheinmetallDropdownItem(value: 'system', label: '跟随系统'),
                      RheinmetallDropdownItem(value: 'light', label: '浅色'),
                      RheinmetallDropdownItem(value: 'dark', label: '深色'),
                      RheinmetallDropdownItem(value: 'glass', label: '毛玻璃'),
                    ],
                    onChanged: candidateSkin != null
                        ? null
                        : (v) => setState(() => _nativeTheme = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RheinmetallDropdown<String>(
                    value: _nativeCommentMode,
                    label: '候选注释',
                    items: const [
                      RheinmetallDropdownItem(value: 'auto', label: '自动'),
                      RheinmetallDropdownItem(value: 'show', label: '始终显示'),
                      RheinmetallDropdownItem(value: 'hide', label: '隐藏'),
                    ],
                    onChanged: (v) => setState(() => _nativeCommentMode = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RheinmetallDropdown<String>(
                    value: candidateSkin?.floating == true
                        ? 'candidate'
                        : _nativePreeditPosition,
                    label: candidateSkin?.floating == true
                        ? '预编辑位置（悬浮栏接管）'
                        : '预编辑位置',
                    items: const [
                      RheinmetallDropdownItem(value: 'inline', label: '跟随光标内联'),
                      RheinmetallDropdownItem(
                        value: 'candidate',
                        label: '仅候选窗',
                      ),
                    ],
                    onChanged: candidateSkin?.floating == true
                        ? null
                        : (v) => setState(() => _nativePreeditPosition = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  '候选字号 ${_nativeFontSize.round()} pt',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                Expanded(
                  child: Slider(
                    value: _nativeFontSize.clamp(12.0, 24.0),
                    min: 12,
                    max: 24,
                    divisions: 12,
                    label: '${_nativeFontSize.round()} pt',
                    onChanged: (v) => setState(() => _nativeFontSize = v),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '候选窗显示预编辑串',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativeShowPreedit,
                      onChanged: (v) => setState(() => _nativeShowPreedit = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '中文标点',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativeChinesePunctuation,
                      onChanged: (v) =>
                          setState(() => _nativeChinesePunctuation = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '繁体输出',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativeTraditional,
                      onChanged: (v) => setState(() => _nativeTraditional = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '邻近键纠错',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativeNeighbor,
                      onChanged: (v) => setState(() => _nativeNeighbor = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        'Shift 切换中英文',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativeShiftAscii,
                      onChanged: (v) => setState(() => _nativeShiftAscii = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      key: const ValueKey('native-cn-en-auto-space'),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '中英自动加空格',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativeCnEnAutoSpace,
                      onChanged: (v) =>
                          setState(() => _nativeCnEnAutoSpace = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      key: const ValueKey('native-datetime-candidates'),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '时间日期候选',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativeDatetimeCandidates,
                      onChanged: (v) =>
                          setState(() => _nativeDatetimeCandidates = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      key: const ValueKey('native-calculator'),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '行内计算器（cC）',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativeCalculator,
                      onChanged: (v) => setState(() => _nativeCalculator = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      key: const ValueKey('native-paired-symbols'),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '括号自动配对',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _nativePairedSymbols,
                      onChanged: (v) =>
                          setState(() => _nativePairedSymbols = v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '模糊音（写入方案补丁，保存后自动重新部署）',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                for (final group in fuzzyPinyinGroups)
                  Tooltip(
                    message: group.example,
                    child: ChoiceChip(
                      key: ValueKey('native-fuzzy-${group.id}'),
                      label: Text(
                        group.title,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      selected: _nativeFuzzyGroups.contains(group.id),
                      onSelected: (_) => _toggleNativeFuzzyGroup(group.id),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 280,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      key: const ValueKey('native-fuzzy-double-pinyin'),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '模糊音也用于双拼',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      subtitle: Text(
                        '关闭后模糊音只影响全拼方案',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      value: _nativeFuzzyDoublePinyin,
                      onChanged: (v) =>
                          setState(() => _nativeFuzzyDoublePinyin = v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${Platform.isMacOS ? '偏好域' : '配置路径'}：${Platform.isMacOS ? _native.domain : _native.storagePath} · 当前已读取 ${_nativePrefs.length} 项配置键',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                color: cs.onSurfaceVariant,
              ),
            ),
            if (_nativeFeedback.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _nativeFeedback,
                  style: TextStyle(fontSize: 12, color: cs.primary),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        _buildAppSwitchCard(cs),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: '局域网快传原生服务（zime.localsend.*）',
          children: [
            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 280,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '启用原生 ZIME 局域网快传服务',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _localSendNativeEnabled,
                      onChanged: (v) =>
                          setState(() => _localSendNativeEnabled = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 280,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '原生 ZIME 自动接受快传请求',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _localSendNativeAutoAccept,
                      onChanged: (v) =>
                          setState(() => _localSendNativeAutoAccept = v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: _saveLocalSendNativePrefs,
                child: const Text('保存快传原生设置', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: Platform.isMacOS
              ? '多模态、在线语音与 AI 润色（写回原生 ZIME）'
              : '多模态、在线语音与 AI 润色（写回本机配置）',
          children: [
            Text(
              Platform.isWindows ? '在线听写与截屏识字' : '长按语音输入 / 多模态动作',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 18,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (Platform.isMacOS)
                  SizedBox(
                    width: 260,
                    child: RheinmetallDropdown<String>(
                      key: ValueKey('voice-hold-$_voiceHoldKey'),
                      value: _voiceHoldKey,
                      label: '长按触发按键',
                      items: const [
                        RheinmetallDropdownItem(value: 'off', label: '关闭'),
                        RheinmetallDropdownItem(
                          value: 'rightOption',
                          label: '右 Option (⌥)（推荐）',
                        ),
                        RheinmetallDropdownItem(
                          value: 'rightCommand',
                          label: '右 Command (⌘)',
                        ),
                        RheinmetallDropdownItem(
                          value: 'fn',
                          label: 'Fn / 地球键 (🌐)',
                        ),
                        RheinmetallDropdownItem(
                          value: 'leftOption',
                          label: '左 Option (⌥)',
                        ),
                      ],
                      onChanged: (v) => setState(() => _voiceHoldKey = v),
                    ),
                  ),
                if (!Platform.isWindows)
                SizedBox(
                  width: 250,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '松开后自动识别并直接上屏',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _voiceHoldAutoCommit,
                      onChanged: (v) =>
                          setState(() => _voiceHoldAutoCommit = v),
                    ),
                  ),
                ),
              ],
            ),
            if (Platform.isMacOS)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '在输入框里单独按住选中的按键说话，松手结束录音。开启自动上屏后，识别结果会直接插入输入框。',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  Platform.isWindows?(_shortcutAvailable?'Ctrl + Alt + Shift + V 开始或结束在线听写，校对后确认上屏。音频和常用词提示会发给所选服务。':'启用在线语音、填写密钥并关闭强制本地离线识别，保存后可使用 Ctrl + Alt + Shift + V。若快捷键被占用，可点击在线听写。音频和常用词提示会发给所选服务。'):
                  '长按触发按键由各平台输入法后端决定；这里保存语音识别、AI 润色与本地识别偏好。',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 12),
            if (Platform.isMacOS)
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: _triggerNativeAction(
                      ZimeNativeBridge.openVoiceInput,
                      '已请求原生 ZIME 打开语音输入',
                    ),
                    icon: const Icon(Icons.mic_rounded, size: 15),
                    label: const Text('打开语音输入', style: TextStyle(fontSize: 12)),
                  ),
                  VoiceMemoryButton(request: (command) async {
                    final response = await _zimeControl!.request(
                      'voice.memory', fields: {'command': command},
                    );
                    if (response['ok'] != true) throw StateError(response['error'].toString());
                    return Map<String, dynamic>.from(response['memory'] as Map);
                  }),
                  OutlinedButton.icon(
                    onPressed: _triggerNativeAction(
                      ZimeNativeBridge.openTextRewriteHud,
                      '已请求原生 ZIME 打开 AI 改写浮窗',
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: const Text(
                      '打开 AI 改写浮窗',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _triggerNativeAction(
                      ZimeNativeBridge.startScreenOcr,
                      '已请求原生 ZIME 截屏识字',
                    ),
                    icon: const Icon(Icons.document_scanner_rounded, size: 15),
                    label: const Text(
                      '截屏识字 (OCR)',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              )
            else if (Platform.isWindows) ...[
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: () => _dictate(false),
                    icon: const Icon(Icons.mic_rounded, size: 15),
                    label: const Text('在线听写', style: TextStyle(fontSize: 12)),
                  ),
                  VoiceMemoryButton(
                    request: (command) async {
                      final view = await _windowsMemory.request(command);
                      if (command['op'] != 'status') unawaited(_exchangeVoice());
                      return view;
                    },
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => RewriteDialog(service: _rewriteService),
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: const Text(
                      '打开 AI 改写浮窗',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _ocrRunning ? null : _runWindowsOcr,
                    icon: _ocrRunning
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.document_scanner_rounded, size: 15),
                    label: Text(
                      _ocrRunning ? '正在识别…' : '截屏识字 (OCR)',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              _actionNote('截屏时 Hub 会暂时隐藏，识别结果可在弹窗复制。'),
            ] else
              _actionNote('截屏识字与语音输入等系统动作暂未在 Linux 提供；当前平台保存同一套接口与识别偏好。'),
            const Divider(height: 32),
            Material(
              type: MaterialType.transparency,
              child: RheinmetallSwitchTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                dense: true,
                title: const Text(
                  '优先使用在线语音大模型（Online ASR）',
                  style: TextStyle(fontSize: 12.5),
                ),
                value: _onlineAsrEnabled,
                onChanged: (v) => setState(() => _onlineAsrEnabled = v),
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final preset in _asrPresets)
                  ChoiceChip(
                    label: Text(
                      preset.name,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: _asrUrlCtrl.text.trim() == preset.url,
                    onSelected: (_) {
                      setState(() {
                        _asrUrlCtrl.text = preset.url;
                        _asrModelCtrl.text = preset.model;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _asrUrlCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'ASR 接口地址',
                      hintText: 'https://api.siliconflow.cn/v1',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _asrModelCtrl,
                    decoration: const InputDecoration(labelText: 'ASR 模型'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _asrKeyCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'ASR API Key'),
            ),
            const Divider(height: 32),
            Material(
              type: MaterialType.transparency,
              child: RheinmetallSwitchTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                dense: true,
                title: const Text(
                  '语音识别后发送至 AI 去口水词、加标点并润色',
                  style: TextStyle(fontSize: 12.5),
                ),
                value: _aiPolishEnabled,
                onChanged: (v) => setState(() => _aiPolishEnabled = v),
              ),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 190,
                  child: RheinmetallDropdown<String>(
                    key: ValueKey('polish-$_aiPolishStyle'),
                    value: _aiPolishStyle,
                    label: '默认润色风格',
                    items: const [
                      RheinmetallDropdownItem(value: 'smooth', label: '口语润色'),
                      RheinmetallDropdownItem(value: 'formal', label: '职场正式'),
                      RheinmetallDropdownItem(value: 'concise', label: '精简要点'),
                      RheinmetallDropdownItem(value: 'casual', label: '轻松聊天'),
                      RheinmetallDropdownItem(
                        value: 'translate',
                        label: '中英互译',
                      ),
                    ],
                    onChanged: (v) => setState(() => _aiPolishStyle = v),
                  ),
                ),
                for (final preset in _llmPresets)
                  ChoiceChip(
                    label: Text(
                      preset.name,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: _aiUrlCtrl.text.trim() == preset.url,
                    onSelected: (_) {
                      setState(() {
                        _aiUrlCtrl.text = preset.url;
                        _aiModelCtrl.text = preset.model;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _aiUrlCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'AI 接口地址',
                      hintText: 'https://api.deepseek.com/v1',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _aiModelCtrl,
                    decoration: const InputDecoration(labelText: 'AI 模型'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _aiKeyCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'AI API Key'),
            ),
            const Divider(height: 32),
            Text(
              Platform.isMacOS
                  ? '本地离线语音兜底与截屏识字（Apple Speech / Vision）'
                  : '本地离线语音兜底与截屏识字偏好（供本机输入法后端读取）',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 200,
                  child: RheinmetallDropdown<String>(
                    key: ValueKey('voice-locale-$_voiceLocale'),
                    value: _voiceLocale,
                    label: '离线识别语言',
                    items: const [
                      RheinmetallDropdownItem(
                        value: 'zh-CN',
                        label: '简体中文 (zh-CN)',
                      ),
                      RheinmetallDropdownItem(
                        value: 'zh-TW',
                        label: '繁體中文 (zh-TW)',
                      ),
                      RheinmetallDropdownItem(
                        value: 'en-US',
                        label: 'English (en-US)',
                      ),
                      RheinmetallDropdownItem(
                        value: 'ja-JP',
                        label: '日本語 (ja-JP)',
                      ),
                    ],
                    onChanged: (v) => setState(() => _voiceLocale = v),
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        '强制本地离线识别',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _voiceOnDeviceOnly,
                      onChanged: (v) => setState(() => _voiceOnDeviceOnly = v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 240,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        'OCR 完成后自动写入剪贴板',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _ocrCopyToClipboard,
                      onChanged: (v) => setState(() => _ocrCopyToClipboard = v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: Material(
                    type: MaterialType.transparency,
                    child: RheinmetallSwitchTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      dense: true,
                      title: const Text(
                        'OCR 完成后尝试直接上屏',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: _ocrAutoInsert,
                      onChanged: (v) => setState(() => _ocrAutoInsert = v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _saveMultimodalNativePrefs,
              child: const Text('保存多模态与 AI 设置', style: TextStyle(fontSize: 12)),
            ),
            _actionNote(
              Platform.isMacOS
                  ? '写入后立即通知原生 ZIME 重新加载偏好。'
                  : Platform.isWindows
                  ? '写入 ${_native.storagePath}，并即时通知 Windows ZIME 后端生效。'
                  : '写入 ${_native.storagePath}，由本机输入法后端读取。',
            ),
          ],
        ),
        const SizedBox(height: 20),
        RheinmetallCard(
          title: '运行时路径与核心状态',
          children: [
            _kvRow(cs, '用户数据目录', _userDir),
            _kvRow(cs, 'SharedSupport', ZimePaths.resolveSharedDataDir()),
            _kvRow(cs, '词库 Manifest', ZimePaths.resolveManifestPath() ?? '未找到'),
            _kvRow(cs, '下载目录', widget.settings.downloadDir),
            _kvRow(cs, '设置文件', ConsoleSettings.filePath(_userDir)),
            _kvRow(cs, 'Rust 动态库', _rust.loadedLibraryPath),
            _kvRow(
              cs,
              'Rust 版本',
              _rust.isLoaded ? 'v${_rust.coreVersion()}' : '未加载',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                _rust.reload();
                setState(_loadData);
              },
              icon: const Icon(Icons.restart_alt_rounded, size: 15),
              label: const Text(
                '重新加载 Rust 动态库',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildClipboardHistoryCard(ColorScheme cs) {
    final store = _clipboardHistory;
    final entries = store?.entries ?? const <ClipboardHistoryEntry>[];
    final listHeight = (entries.length * 56.0).clamp(0.0, 320.0);
    return RheinmetallCard(
      title: '剪贴板历史（本机记录）',
      trailing: entries.isEmpty
          ? null
          : OutlinedButton(
              key: const ValueKey('clipboard-history-clear-unpinned'),
              onPressed: _clearClipboardHistoryUnpinned,
              child: const Text('清理未固定', style: TextStyle(fontSize: 12)),
            ),
      children: [
        Text(
          'Hub 在后台记录复制过的文本，仅保存在本机 ${ZimePaths.clipboardHistoryFile}；固定项不参与条数/天数清理。',
          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Material(
          type: MaterialType.transparency,
          child: RheinmetallSwitchTile(
            key: const ValueKey('clipboard-history-enabled'),
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            dense: true,
            title: const Text('记录复制的文本到本机历史', style: TextStyle(fontSize: 12.5)),
            subtitle: Text(
              _clipboardHistoryEnabled
                  ? '后台轮询中，复制新文本后自动记入'
                  : '默认关闭，开启后从当前剪贴板基线开始记录',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
            value: _clipboardHistoryEnabled,
            onChanged: (v) {
              setState(() => _clipboardHistoryEnabled = v);
              _saveClipboardHistorySettings();
            },
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 170,
              child: RheinmetallDropdown<int>(
                key: ValueKey(
                  'clipboard-history-count-$_clipboardHistoryMaxCount',
                ),
                value: _clipboardHistoryMaxCount,
                label: '保留条数',
                menuMaxHeight: 180,
                items: [
                  for (final value in clipboardHistoryCountOptions)
                    RheinmetallDropdownItem(
                      value: value,
                      label: value == 0 ? '不限' : '$value 条',
                    ),
                ],
                onChanged: (v) {
                  setState(() => _clipboardHistoryMaxCount = v);
                  _saveClipboardHistorySettings();
                },
              ),
            ),
            SizedBox(
              width: 160,
              child: RheinmetallDropdown<int>(
                key: ValueKey(
                  'clipboard-history-days-$_clipboardHistoryKeepDays',
                ),
                value: _clipboardHistoryKeepDays,
                label: '保留天数',
                menuMaxHeight: 180,
                items: [
                  for (final value in clipboardHistoryDayOptions)
                    RheinmetallDropdownItem(
                      value: value,
                      label: value == 0 ? '不过期' : '$value 天',
                    ),
                ],
                onChanged: (v) {
                  setState(() => _clipboardHistoryKeepDays = v);
                  _saveClipboardHistorySettings();
                },
              ),
            ),
            Text(
              '当前 ${entries.length} 条（未固定 ${store?.unpinnedCount ?? 0} 条）',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ],
        ),
        if (_clipboardHistoryMessage.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _clipboardHistoryMessage,
              style: TextStyle(fontSize: 12, color: cs.primary),
            ),
          ),
        const SizedBox(height: 14),
        if (entries.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: cs.surfaceContainer,
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              '还没有记录。开启上方开关后，在任意应用里复制文本，这里会出现历史；可固定、复制或删除单条记录。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          )
        else
          SizedBox(
            height: listHeight,
            child: ListView.separated(
              key: const ValueKey('clipboard-history-list'),
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final preview = entry.text
                    .replaceAll('\r', '')
                    .replaceAll('\n', ' ');
                return Container(
                  key: ValueKey('clipboard-history-entry-${entry.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(2),
                    border: entry.pinned
                        ? Border.all(color: cs.primary.withValues(alpha: 0.35))
                        : null,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        entry.pinned
                            ? Icons.push_pin_rounded
                            : Icons.notes_rounded,
                        size: 16,
                        color: entry.pinned ? cs.primary : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              preview,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            Text(
                              _formatClipboardHistoryTime(entry.updatedAt),
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: ValueKey('clipboard-history-pin-${entry.id}'),
                        tooltip: entry.pinned ? '取消固定' : '固定',
                        onPressed: () => _toggleClipboardHistoryPin(entry.id),
                        icon: Icon(
                          entry.pinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          size: 16,
                        ),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                      ),
                      IconButton(
                        key: ValueKey('clipboard-history-copy-${entry.id}'),
                        tooltip: '复制到剪贴板',
                        onPressed: () => _copyClipboardHistoryEntry(entry.text),
                        icon: const Icon(Icons.content_copy_rounded, size: 15),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                      ),
                      IconButton(
                        key: ValueKey('clipboard-history-remove-${entry.id}'),
                        tooltip: '删除',
                        onPressed: () => _removeClipboardHistoryEntry(entry.id),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                        ),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildAppSwitchCard(ColorScheme cs) {
    final supported = _native.isSupported;
    return RheinmetallCard(
      title: '按应用自动切换中英文（zime.appSwitch.*）',
      children: [
        Material(
          type: MaterialType.transparency,
          child: RheinmetallSwitchTile(
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            title: const Text('启用按应用自动切换中英文', style: TextStyle(fontSize: 13)),
            subtitle: Text(
              '切换到配置的应用时自动切到指定中英文模式；未配置的应用保持当前模式，应用内手动 Shift 切换不会被覆盖',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
            value: _appSwitchEnabled,
            onChanged: supported
                ? (v) => setState(() {
                    _appSwitchEnabled = v;
                    _appSwitchFeedback = '';
                  })
                : null,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              '应用规则（${_appSwitchRules.length}）',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
            const Spacer(),
            OutlinedButton.icon(
              key: const ValueKey('appswitch-add'),
              onPressed: supported ? _addAppSwitchRule : null,
              icon: const Icon(Icons.add_rounded, size: 15),
              label: const Text('添加应用', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_appSwitchRules.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.75),
                width: 0.8,
              ),
            ),
            child: Text(
              supported
                  ? '尚未配置应用规则。点击“添加应用”从本机运行中的应用选择，或手动输入标识（macOS Bundle ID / Windows 进程名 / Linux 进程名）。'
                  : '当前平台（${Platform.operatingSystem}）不支持读写本机配置，无法保存按应用切换规则。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          )
        else
          for (final rule in _appSwitchRules) _buildAppSwitchRuleRow(cs, rule),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const ValueKey('appswitch-save'),
          onPressed: supported ? _saveAppSwitchPrefs : null,
          icon: const Icon(Icons.save_rounded, size: 15),
          label: const Text('保存自动切换设置', style: TextStyle(fontSize: 12)),
        ),
        _actionNote(
          Platform.isMacOS
              ? '写入后立即通知原生 ZIME 生效'
              : '写入本机配置；macOS 原生 ZIME 即时生效，Windows/Linux 由输入法后端读取同一规则',
        ),
        if (_appSwitchFeedback.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _appSwitchFeedback,
              style: TextStyle(fontSize: 12, color: cs.primary),
            ),
          ),
      ],
    );
  }

  Widget _buildAppSwitchRuleRow(ColorScheme cs, AppSwitchRule rule) {
    final supported = _native.isSupported;
    return Container(
      key: ValueKey('appswitch-rule-${rule.bundleId}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.75),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  rule.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  rule.bundleId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 128,
            child: RheinmetallDropdown<String>(
              key: ValueKey('appswitch-rule-mode-${rule.bundleId}'),
              value: rule.mode,
              label: '切换模式',
              menuMaxHeight: 140,
              items: const [
                RheinmetallDropdownItem(value: 'chinese', label: '中文'),
                RheinmetallDropdownItem(value: 'english', label: '英文'),
              ],
              onChanged: supported
                  ? (v) => _setAppSwitchRuleMode(rule.bundleId, v)
                  : null,
            ),
          ),
          const SizedBox(width: 2),
          IconButton(
            key: ValueKey('appswitch-rule-remove-${rule.bundleId}'),
            tooltip: '移除规则',
            onPressed: supported
                ? () => _removeAppSwitchRule(rule.bundleId)
                : null,
            icon: const Icon(Icons.delete_outline_rounded, size: 17),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
        ],
      ),
    );
  }

  Future<List<AppSwitchApp>> _loadAppSwitchApps(bool forceRefresh) async {
    final control = _zimeControl;
    if (control != null) {
      final response = await control.request(
        'appswitch.list_apps',
        fields: {'force': forceRefresh},
        timeout: const Duration(seconds: 25),
      );
      return decodeAppSwitchApps(response);
    }
    final apps = await loadRunningAppsForPlatform(os: Platform.operatingSystem);
    if (apps.isEmpty) {
      throw Exception('未读取到正在运行的应用，可在下方手动输入标识');
    }
    return apps;
  }

  Future<void> _addAppSwitchRule() async {
    final rule = await showDialog<AppSwitchRule>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AppSwitchPickerDialog(loadApps: _loadAppSwitchApps),
    );
    if (!mounted || rule == null) return;
    setState(() {
      final index = _appSwitchRules.indexWhere(
        (r) => r.bundleId == rule.bundleId,
      );
      if (index >= 0) {
        final updated = [..._appSwitchRules];
        updated[index] = rule;
        _appSwitchRules = updated;
      } else {
        _appSwitchRules = [..._appSwitchRules, rule];
      }
      _appSwitchFeedback = '规则已更新，点击“保存自动切换设置”后生效';
    });
  }

  void _setAppSwitchRuleMode(String bundleId, String mode) {
    setState(() {
      _appSwitchRules = [
        for (final rule in _appSwitchRules)
          if (rule.bundleId == bundleId) rule.copyWith(mode: mode) else rule,
      ];
      _appSwitchFeedback = '规则已修改，点击“保存自动切换设置”后生效';
    });
  }

  void _removeAppSwitchRule(String bundleId) {
    setState(() {
      _appSwitchRules = [
        for (final rule in _appSwitchRules)
          if (rule.bundleId != bundleId) rule,
      ];
      _appSwitchFeedback = '规则已移除，点击“保存自动切换设置”后生效';
    });
  }

  void _saveAppSwitchPrefs() {
    if (!_native.isSupported) {
      setState(() => _appSwitchFeedback = '当前平台不支持写入本机配置');
      return;
    }
    final results = <bool>[
      _native.writeBool(appSwitchEnabledKey, _appSwitchEnabled),
      _native.writeString(
        appSwitchRulesKey,
        encodeAppSwitchRules(_appSwitchRules),
      ),
    ];
    final ok = results.every((e) => e);
    if (ok) unawaited(ZimeNativeBridge.notifyPreferencesChanged());
    final refreshed = _native.readAllSync(_nativePrefKeys);
    setState(() {
      _nativePrefs = refreshed;
      if (ok) {
        _appSwitchEnabled = _readNativeBool(
          appSwitchEnabledKey,
          _appSwitchEnabled,
        );
        _appSwitchRules = decodeAppSwitchRules(refreshed[appSwitchRulesKey]);
      }
      _appSwitchFeedback = ok
          ? '已写回按应用切换设置（${_appSwitchRules.length} 条规则）至 ${Platform.isMacOS ? _native.domain : _native.storagePath}$_notifyNativeSuffix'
          : '按应用切换设置写入失败';
    });
  }

  void _reloadNativePrefs() {
    if (!_native.isSupported) {
      setState(() => _nativeFeedback = '当前平台不支持读取本机配置');
      return;
    }
    final prefs = _native.readAllSync(_nativePrefKeys);
    setState(() {
      _nativePrefs = prefs;
      _initNativeUiValues();
      _syncConfigRevision = _readNativeInt(
        'zime.sync.configRevision',
        _syncConfigRevision,
      );
      _nativeFeedback = '已从$_prefsStoreName重新读取 ${prefs.length} 项';
    });
    unawaited(_applyClipboardSyncServer());
  }

  List<bool> _writeNativePreferences() {
    return <bool>[
      _native.writeString('zime.rime.activeSchemaId', _activeSchemaId),
      _native.writeString('zime.candidate.orientation', _nativeOrientation),
      _native.writeString('zime.candidate.theme', _nativeTheme),
      _native.writeDouble('zime.candidate.fontSize', _nativeFontSize),
      _native.writeBool('zime.candidate.showPreedit', _nativeShowPreedit),
      _native.writeString('zime.candidate.comments', _nativeCommentMode),
      _native.writeString(
        'zime.candidate.preeditPosition',
        _nativePreeditPosition,
      ),
      _native.writeBool(appSwitchEnabledKey, _appSwitchEnabled),
      _native.writeString(
        appSwitchRulesKey,
        encodeAppSwitchRules(_appSwitchRules),
      ),
      _native.writeBool(
        'zime.typing.chinesePunctuation',
        _nativeChinesePunctuation,
      ),
      _native.writeBool('zime.typing.traditionalOutput', _nativeTraditional),
      _native.writeBool('zime.typing.neighborCorrection', _nativeNeighbor),
      _native.writeBool(cnEnAutoSpaceKey, _nativeCnEnAutoSpace),
      _native.writeBool(datetimeCandidatesKey, _nativeDatetimeCandidates),
      _native.writeBool(calculatorKey, _nativeCalculator),
      _native.writeBool(pairedSymbolsKey, _nativePairedSymbols),
      _native.writeStringArray(fuzzyPinyinKey, _nativeFuzzyGroups),
      _native.writeBool(fuzzyDoublePinyinKey, _nativeFuzzyDoublePinyin),
      _native.writeBool('zime.behavior.shiftToggleAscii', _nativeShiftAscii),
      _native.writeBool('zime.sync.enabled', _clipboardSyncEnabled),
      _native.writeInt('zime.sync.port', _clipboardSyncPort),
      _native.writeBool('zime.sync.allowSend', _clipboardAllowSend),
      _native.writeBool('zime.sync.allowReceive', _clipboardAllowReceive),
      _native.writeString(
        'zime.sync.pairingCode',
        widget.settings.syncPairingCode,
      ),
      _native.writeBool('zime.localsend.enabled', _localSendNativeEnabled),
      _native.writeBool(
        'zime.localsend.autoAccept',
        _localSendNativeAutoAccept,
      ),
      _native.writeBool(clipboardHistoryEnabledKey, _clipboardHistoryEnabled),
      _native.writeInt(clipboardHistoryMaxCountKey, _clipboardHistoryMaxCount),
      _native.writeInt(clipboardHistoryKeepDaysKey, _clipboardHistoryKeepDays),
    ];
  }

  void _toggleNativeFuzzyGroup(String id) {
    setState(() {
      final next = _nativeFuzzyGroups.toSet();
      if (!next.add(id)) next.remove(id);
      _nativeFuzzyGroups = encodeFuzzyPinyinGroupIds(next);
    });
  }

  void _saveNativePreferences() {
    if (!_native.isSupported) {
      setState(() => _nativeFeedback = '当前平台不支持写入本机配置');
      return;
    }
    final results = _writeNativePreferences();
    final ok = results.every((e) => e);
    if (ok) {
      unawaited(_applyNativeSyncConfig());
    }
    setState(() {
      _nativePrefs = _native.readAllSync(_nativePrefKeys);
      _nativeFeedback = ok
          ? '已写回 ${results.length} 项$_prefsStoreName（${Platform.isMacOS ? _native.domain : _native.storagePath}）$_notifyNativeSuffix'
          : '部分本机配置写入失败（成功 ${results.where((e) => e).length}/${results.length}）';
    });
  }

  void _saveLocalSendNativePrefs() {
    if (!_native.isSupported) {
      setState(() => _nativeFeedback = '当前平台不支持写入本机配置');
      return;
    }
    final results = <bool>[
      _native.writeBool('zime.localsend.enabled', _localSendNativeEnabled),
      _native.writeBool(
        'zime.localsend.autoAccept',
        _localSendNativeAutoAccept,
      ),
      _native.writeBool(clipboardHistoryEnabledKey, _clipboardHistoryEnabled),
      _native.writeInt(clipboardHistoryMaxCountKey, _clipboardHistoryMaxCount),
      _native.writeInt(clipboardHistoryKeepDaysKey, _clipboardHistoryKeepDays),
    ];
    final ok = results.every((e) => e);
    if (ok) unawaited(ZimeNativeBridge.notifyPreferencesChanged());
    setState(() {
      _nativePrefs = _native.readAllSync(_nativePrefKeys);
      _nativeFeedback = ok
          ? '局域网快传设置已写回$_prefsStoreName$_notifyNativeSuffix'
          : '局域网快传设置写入失败';
    });
  }

  Future<void> _runWindowsOcr() async {
    if (_ocrRunning || !Platform.isWindows) return;
    setState(() {
      _ocrRunning = true;
      _nativeFeedback = '正在截屏识别，Hub 窗口会暂时隐藏…';
    });
    final canHide = _desktopShell.supportsTray;
    if (canHide) {
      await _desktopShell.hideToTray();
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    WindowsOcrResult result;
    try {
      result = await captureWindowsScreen(locale: _voiceLocale);
    } finally {
      if (canHide) await _desktopShell.showWindow();
    }
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _ocrRunning = false;
        _nativeFeedback = result.error ?? '截屏识字失败';
      });
      return;
    }
    final text = result.text.trim();
    if (text.isEmpty) {
      setState(() {
        _ocrRunning = false;
        _nativeFeedback = 'OCR 完成，但没有识别到文字';
      });
      return;
    }
    var copied = false;
    if (_ocrCopyToClipboard) {
      try {
        await Clipboard.setData(ClipboardData(text: text));
        copied = true;
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _ocrRunning = false;
      _nativeFeedback = copied ? 'OCR 完成，已复制到剪贴板' : 'OCR 完成';
    });
    await _showOcrResultDialog(text);
  }

  Future<void> _showOcrResultDialog(String text) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('截屏识字结果'),
        content: SizedBox(
          width: 480,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: SingleChildScrollView(child: SelectableText(text)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await Clipboard.setData(ClipboardData(text: text));
              } catch (_) {}
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('复制并关闭'),
          ),
        ],
      ),
    );
  }

  void _saveMultimodalNativePrefs() {
    if (!_native.isSupported) {
      setState(() => _nativeFeedback = '当前平台不支持写入本机配置');
      return;
    }
    final results = <bool>[
      _native.writeString('zime.multimodal.voiceHoldKey', _voiceHoldKey),
      _native.writeBool(
        'zime.multimodal.voiceHoldAutoCommit',
        _voiceHoldAutoCommit,
      ),
      _native.writeString('zime.multimodal.voiceLocale', _voiceLocale),
      _native.writeBool(
        'zime.multimodal.voiceOnDeviceOnly',
        _voiceOnDeviceOnly,
      ),
      _native.writeBool(
        'zime.multimodal.ocrCopyToClipboard',
        _ocrCopyToClipboard,
      ),
      _native.writeBool('zime.multimodal.ocrAutoInsert', _ocrAutoInsert),
      _native.writeBool('zime.ai.onlineAsrEnabled', _onlineAsrEnabled),
      _native.writeString('zime.ai.onlineAsrBaseURL', _asrUrlCtrl.text.trim()),
      _native.writeString('zime.ai.onlineAsrApiKey', _asrKeyCtrl.text.trim()),
      _native.writeString('zime.ai.onlineAsrModel', _asrModelCtrl.text.trim()),
      _native.writeBool('zime.ai.polishEnabled', _aiPolishEnabled),
      _native.writeString('zime.ai.apiBaseURL', _aiUrlCtrl.text.trim()),
      _native.writeString('zime.ai.apiKey', _aiKeyCtrl.text.trim()),
      _native.writeString('zime.ai.model', _aiModelCtrl.text.trim()),
      _native.writeString('zime.ai.polishStyle', _aiPolishStyle),
    ];
    final ok = results.every((e) => e);
    if (ok) unawaited(_configureVoiceShortcut());
    if (ok) unawaited(ZimeNativeBridge.notifyPreferencesChanged());
    setState(() {
      _nativePrefs = _native.readAllSync(_nativePrefKeys);
      _nativeFeedback = ok
          ? '已写回多模态与 AI 配置（${results.length} 项）至 $_prefsTargetDesc$_notifyNativeSuffix'
          : '部分多模态与 AI 配置写入失败（成功 ${results.where((e) => e).length}/${results.length}）';
    });
  }

  Future<void> _redeployRime() async {
    setState(() => _deployMessage = '正在通知原生 ZIME 重新部署…');
    final ok = await ZimeNativeBridge.redeployRime();
    if (!mounted) return;
    setState(() {
      _deployMessage = ok ? '已请求 ZIME 重新部署 Rime' : '通知失败：请确认原生 ZIME 已安装并正在运行';
    });
  }

  Future<void> _openUserDirectory() async {
    final ok = await ZimeNativeBridge.openPath(_userDir);
    if (!mounted) return;
    if (!ok) {
      setState(() => _deployMessage = '无法打开配置目录：$_userDir');
    }
  }

  VoidCallback _triggerNativeAction(
    Future<bool> Function() action,
    String successMessage,
  ) {
    return () {
      unawaited(() async {
        final ok = await action();
        if (!mounted) return;
        setState(() {
          _nativeFeedback = ok
              ? successMessage
              : Platform.isMacOS
              ? '无法通知原生 ZIME（请确认 ZIME 正在运行）'
              : '当前平台暂无可调用的原生 ZIME 动作';
        });
      }());
    };
  }

  void _saveSettings() {
    final alias = _aliasCtrl.text.trim();
    final dir = _downloadDirCtrl.text.trim();
    if (alias.isEmpty || dir.isEmpty) {
      setState(() => _settingsFeedback = '别名与接收目录不能为空');
      return;
    }
    final old = widget.settings.copy();
    widget.settings.localSendAlias = alias;
    widget.settings.downloadDir = dir;
    widget.settings.autoAcceptText = _autoAcceptText;
    widget.settings.autoCopyReceivedText = _autoCopyReceivedText;
    final ok = widget.settings.save(_userDir);
    final needsLocalSendRestart =
        old.localSendAlias != alias ||
        old.downloadDir != dir ||
        old.autoAcceptText != _autoAcceptText;
    if (needsLocalSendRestart) {
      unawaited(_recreateLocalSend());
    }
    setState(() {
      _settingsFeedback = ok
          ? '已保存到 ${ConsoleSettings.filePath(_userDir)}'
          : '保存失败：无法写入设置文件';
    });
  }

  // ---------------------------------------------------------------------------
  // 免扫码局域网配对（LocalSend 自动发现 + 6 位确认码）
  // ---------------------------------------------------------------------------

  Widget _buildIncomingPairingBanner(ColorScheme cs, RheinmetallTokens tokens) {
    final pending = _localSend.pendingPairRequests;
    if (pending.isEmpty) return const SizedBox.shrink();
    final req = pending.first;
    final formattedCode = req.code.length == 6
        ? '${req.code.substring(0, 3)} ${req.code.substring(3)}'
        : req.code;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.92),
        border: Border(
          bottom: BorderSide(color: cs.primary.withValues(alpha: 0.5), width: 1),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.link_rounded, size: 20, color: cs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '收到来自「${req.fromAlias}」（${req.fromIp}）的局域网同步配对请求',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: cs.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '请核对对方屏幕上的 6 位确认码：$formattedCode',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: () => unawaited(_localSend.rejectPairing(req.requestId)),
            child: const Text('拒绝', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _meshOwner.isNotEmpty || (Platform.isWindows&&_lanPeerClient!=null) ? null : () {
              if(!Platform.isWindows)_recordNetworkedPeerId(req.fromDeviceId);
              unawaited(_localSend.approvePairing(req.requestId));
              setState(() {});
            },
            icon: const Icon(Icons.check_rounded, size: 15),
            label: Text(_meshOwner.isNotEmpty ? '请先交还管理权' : '同意配对', style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildNearbyLanPairingCard(ColorScheme cs) {
    final tokens = RheinmetallTokens.of(context);
    final zimeHosts = _peers.where((p) => p.isZimeSyncHost).toList();
    final zimeAll = _peers.where((p) => p.isZimePeer).toList();
    final networkedPeers = zimeAll.where(_isPeerAlreadyNetworked).toList();
    final unpairedPeers = zimeAll.where((p) => !_isPeerAlreadyNetworked(p)).toList();
    final client = _lanPeerClient;
    final hasActiveMesh =
        client != null || networkedPeers.isNotEmpty || _syncFollowers.isNotEmpty;
    final showDiscoveryArea =
        !hasActiveMesh || _showNearbyDiscovery || _pairingInProgress;
    final formattedOutCode = _outgoingPairCode.length == 6
        ? '${_outgoingPairCode.substring(0, 3)} ${_outgoingPairCode.substring(3)}'
        : _outgoingPairCode;

    return RheinmetallCard(
      title: hasActiveMesh ? '局域网直连与组网状态' : '局域网免扫码配对（Mac · Windows · Android 自动发现）',
      code: 'MODULE // LAN DISCOVERY',
      trailing: hasActiveMesh && !_showNearbyDiscovery
          ? OutlinedButton.icon(
              onPressed: () {
                setState(() => _showNearbyDiscovery = true);
                unawaited(_localSend.scanNearby());
              },
              icon: const Icon(Icons.add_link_rounded, size: 15),
              label: Text(
                unpairedPeers.isNotEmpty
                    ? '添加新设备（${unpairedPeers.length}）'
                    : '添加 / 切换设备',
                style: const TextStyle(fontSize: 12),
              ),
            )
          : OutlinedButton.icon(
              onPressed: () => unawaited(_localSend.scanNearby()),
              icon: const Icon(Icons.radar_rounded, size: 15),
              label: const Text('扫描附近设备', style: TextStyle(fontSize: 12)),
            ),
      children: [
        if (_meshGrants.isEmpty && client?.managed != true) MeshTopology(nodes: [
          if (client != null)
            (
              name: client.peerName,
              mobile: false,
              link: client.isOnline ? MeshLink.direct : MeshLink.offline,
            ),
          for (final peer in networkedPeers)
            if (client == null ||
                (peer.ip != Uri.tryParse(client.peerUrl)?.host &&
                    (widget.settings.pairedLanPeerId.isEmpty ||
                        peer.zimeSync?.deviceId != widget.settings.pairedLanPeerId)))
              (
                name: peer.alias,
                mobile: peer.deviceType == 'mobile',
                link: _myMeshId.isNotEmpty && peer.zimeSync?.meshId == _myMeshId
                    ? MeshLink.mesh
                    : MeshLink.known,
              ),
        ]),
        if (!hasActiveMesh) ...[
          Text(
            '复用 LocalSend 组播自动发现同一 Wi-Fi 下的 Mac、Windows 与 Android 设备。点「一键配对」并在对方屏幕上核对 6 位确认码点「同意」，即可免扫码直连同步剪贴板、短语与输入统计。',
            style: TextStyle(fontSize: 12, height: 1.45, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
        ],
        if (client != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: (client.isOnline ? tokens.success : tokens.amber)
                    .withValues(alpha: 0.6),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      client.isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                      size: 18,
                      color: client.isOnline ? tokens.success : tokens.amber,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '已配对：${client.peerName}（${client.peerUrl}）',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    RheinmetallStatusTag(
                      label: client.isOnline ? '直连在线' : '等待重连',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  client.statusText,
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: client.isSyncing ? null : _syncPairedLanPeerNow,
                      icon: client.isSyncing
                          ? const SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync_rounded, size: 15),
                      label: Text(
                        client.isSyncing ? '同步中…' : '立即双向同步短语与统计',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => unawaited(client.probe()),
                      icon: const Icon(Icons.refresh_rounded, size: 15),
                      label: const Text('检测连接', style: TextStyle(fontSize: 12)),
                    ),
                    if(!client.managed||!client.isOnline)
                    OutlinedButton.icon(
                      onPressed: _disconnectPairedLanPeer,
                      icon: const Icon(Icons.link_off_rounded, size: 15),
                      label: const Text('断开配对', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_pairingInProgress && _outgoingPairCode.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: cs.primary.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '等待「$_outgoingPairTarget」确认配对…',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '6 位确认码：$formattedOutCode',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          color: cs.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () {
                    _localSend.cancelOutgoingPairing();
                    setState(() {
                      _pairingInProgress = false;
                      _outgoingPairCode = '';
                    });
                  },
                  child: const Text('取消', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (showDiscoveryArea) ...[
          if (hasActiveMesh)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Text(
                    unpairedPeers.isEmpty
                        ? '附近暂无其他未组网的 ZIME 设备'
                        : '附近未组网设备（${unpairedPeers.length}）',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() => _showNearbyDiscovery = false),
                    child: const Text('收起', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          if (unpairedPeers.isEmpty && !hasActiveMesh)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(2),
              ),
              child: Text(
                '暂未扫描到附近的 ZIME 设备（当前已发现 ${_peers.length} 台 LocalSend 设备）。请确保对端电脑或手机已打开 ZIME 并连接同一 Wi-Fi，然后点击右上角「扫描附近设备」。',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            )
          else
            for (final peer in unpairedPeers)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.7),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      peer.deviceType == 'mobile'
                          ? Icons.phone_android_rounded
                          : Icons.computer_rounded,
                      size: 18,
                      color: cs.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            peer.alias,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${peer.deviceModel} · ${peer.ip}${peer.isZimeSyncHost ? ' · 同步端口 ${peer.zimeSync!.syncPort}' : ' · 移动设备（可在手机端点击本机发起配对）'}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (peer.isZimeSyncHost)
                      FilledButton.icon(
                        onPressed: _pairingInProgress
                            ? null
                            : () => unawaited(_startZeroQrPairing(peer)),
                        icon: const Icon(Icons.link_rounded, size: 15),
                        label: const Text(
                          '一键配对',
                          style: TextStyle(fontSize: 12),
                        ),
                      )
                    else
                      const RheinmetallStatusTag(label: '手机端发起'),
                  ],
                ),
              ),
        ],
        if (_lanPairFeedback.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            _lanPairFeedback,
            style: TextStyle(
              fontSize: 12,
              color: _lanPairFeedbackOk ? cs.primary : cs.error,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            if (Platform.isMacOS || Platform.isWindows)
              const Expanded(child: Text('请在手机或电脑上扫描附近设备，核对确认码后授权。旧共享码已停用。',style:TextStyle(fontSize:12)))
            else TextButton.icon(
              onPressed: () => setState(() => _showFallbackQr = !_showFallbackQr),
              icon: Icon(
                _showFallbackQr ? Icons.expand_less_rounded : Icons.qr_code_2_rounded,
                size: 16,
              ),
              label: Text(
                _showFallbackQr ? '收起备用二维码' : '受限网络？显示备用二维码 / 手动配对码',
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
            const Spacer(),
            Text(
              hasActiveMesh
                  ? '已组网 ${networkedPeers.length} 台 · 未配对 ${unpairedPeers.length} 台'
                  : '已发现 ZIME 主机 ${zimeHosts.length} 台',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 关于 / 核心诊断
  // ---------------------------------------------------------------------------

  Widget _buildAboutTab(ColorScheme cs) {
    final promptPreview = _rust.aiPolishPrompt(_aiPreviewStyle, const [
      'ZIME',
      '莱茵金属',
      'LocalSend',
    ]);
    return ListView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      children: [
        RheinmetallCard(
          title: 'ZIME 跨端架构诊断（薄原生输入壳 + Flutter 控制中心 + Rust 核心）',
          children: [
            _kvRow(
              cs,
              '运行平台',
              '${Platform.operatingSystem} (${Platform.operatingSystemVersion})',
            ),
            _kvRow(
              cs,
              'Rust zime-core',
              _rust.isLoaded
                  ? '已直连 FFI · v${_rust.coreVersion()}'
                  : '未加载（Dart 兜底）',
            ),
            _kvRow(cs, '动态库路径', _rust.loadedLibraryPath),
            _kvRow(
              cs,
              '短语编码校验',
              _rust.phraseCodeValid('dz')
                  ? 'zime_phrase_code_valid 可用'
                  : 'Dart 兜底校验',
            ),
            if (_rust.loadError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SelectableText(
                  '加载尝试记录：\n${_rust.loadError}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: cs.error,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'Rust 统一 AI 润色 Prompt 实时验证',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              children: [
                for (final s in const [
                  'smooth',
                  'formal',
                  'concise',
                  'casual',
                  'translate',
                ])
                  ChoiceChip(
                    label: Text(s, style: const TextStyle(fontSize: 11.5)),
                    selected: _aiPreviewStyle == s,
                    onSelected: (_) => setState(() => _aiPreviewStyle = s),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(2),
              ),
              child: Text(
                promptPreview,
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Shared helpers
  // ---------------------------------------------------------------------------

  Widget _metricTile(ColorScheme cs, String label, String value) {
    final tokens = RheinmetallTokens.of(context);
    return Container(
      width: 168,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tokens.panelTop, tokens.panelBottom],
        ),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.7),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 14, height: 2, color: cs.primary),
              const Spacer(),
              Container(
                width: 4,
                height: 4,
                color: tokens.amber.withValues(alpha: 0.75),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.2,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionNote(String text) {
    return RheinmetallInfoNote(
      text: text,
      padding: const EdgeInsets.only(top: 12),
    );
  }

  Widget _kvRow(ColorScheme cs, String k, String v) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.32),
            width: 0.7,
          ),
        ),
      ),
      child: Row(
        children: [
          Text(
            k,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: cs.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _fmtInt(int value) {
    final s = value.toString();
    final negative = s.startsWith('-');
    final digits = negative ? s.substring(1) : s;
    final buf = StringBuffer(negative ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  static String _percent(double? v) =>
      v == null ? '—' : '${(v * 100).toStringAsFixed(1)}%';

  static String _formatDateTime(DateTime? d) {
    if (d == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }
}

const String multicastAddress = LocalSendHubClient.multicastAddr;

class _HubClipboardStore extends ClipboardTextStore {
  @override
  Future<String?> readText() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  }

  @override
  Future<bool> writeText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  }
}
