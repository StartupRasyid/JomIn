import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/media_picker_service.dart';

class CanvasLinkStickerData {
  final String id;
  final String type; // registration_link | speaker_bio | product_link | info_popup
  final String label;
  final String targetUrl;
  final String popupContent;
  final double posX;
  final double posY;

  const CanvasLinkStickerData({
    required this.id,
    required this.type,
    required this.label,
    this.targetUrl = '',
    this.popupContent = '',
    required this.posX,
    required this.posY,
  });

  bool get isInfoPopup => type == 'info_popup';

  CanvasLinkStickerData copyWith({
    String? type,
    String? label,
    String? targetUrl,
    String? popupContent,
    double? posX,
    double? posY,
  }) {
    return CanvasLinkStickerData(
      id: id,
      type: type ?? this.type,
      label: label ?? this.label,
      targetUrl: targetUrl ?? this.targetUrl,
      popupContent: popupContent ?? this.popupContent,
      posX: posX ?? this.posX,
      posY: posY ?? this.posY,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'label': label,
        if (targetUrl.isNotEmpty) 'targetUrl': targetUrl,
        if (popupContent.isNotEmpty) 'popupContent': popupContent,
        'posX': posX,
        'posY': posY,
      };
}

class EditorCanvasArgs {
  final List<PickedMediaResult> selectedMediaList;
  final String initialDescription;
  final List<CanvasLinkStickerData> stickers;

  const EditorCanvasArgs({
    required this.selectedMediaList,
    this.initialDescription = '',
    this.stickers = const [],
  });
}

enum _TextBgMode { none, solid, translucent }

enum _CanvasFontStyle { classic, headline, mono, serif }

class _CanvasTextItem {
  final String id;
  String text;
  Offset offset; // normalized 0.0 - 1.0
  double fontSize;
  double rotation;
  TextAlign textAlign;
  Color color;
  _TextBgMode bgMode;
  _CanvasFontStyle fontStyle;

  _CanvasTextItem({
    required this.id,
    required this.text,
    required this.offset,
    this.fontSize = 18.0,
    this.rotation = 0.0,
    this.textAlign = TextAlign.center,
    this.color = Colors.white,
    this.bgMode = _TextBgMode.translucent,
    this.fontStyle = _CanvasFontStyle.classic,
  });
}

class EditorCanvasScreen extends StatefulWidget {
  final List<PickedMediaResult> selectedMediaList;

  const EditorCanvasScreen({
    super.key,
    required this.selectedMediaList,
  });

  @override
  State<EditorCanvasScreen> createState() => _EditorCanvasScreenState();
}

class _EditorCanvasScreenState extends State<EditorCanvasScreen> {
  final PageController _pageController = PageController();
  final TextEditingController _textController = TextEditingController();
  final FocusNode _textFocusNode = FocusNode();

  int _currentSlide = 0;
  bool _isEditingText = false;
  bool _showEmojiTray = false;

  // Multiple text overlays & interactive stickers
  final List<_CanvasTextItem> _textItems = [];
  final List<CanvasLinkStickerData> _linkStickers = [];

  // Active text item being created or edited
  String? _editingTextId;
  double _draftFontSize = 18.0;
  TextAlign _draftAlign = TextAlign.center;
  Color _draftColor = Colors.white;
  _TextBgMode _draftBgMode = _TextBgMode.translucent;
  _CanvasFontStyle _draftFontStyle = _CanvasFontStyle.classic;

  // Gesture baseline trackers
  double _gestureBaseFontSize = 18.0;
  double _gestureBaseRotation = 0.0;

  // Drag-to-trash state
  bool _isDraggingItem = false;
  bool _isHoveringTrash = false;
  String? _draggingItemId;

  static const List<Color> _igPalette = [
    Colors.white,
    Colors.black,
    Color(0xFF4F0029), // JomIn Maroon
    Color(0xFFFFC107), // Amber
    Color(0xFF00E5FF), // Cyan
    Color(0xFF69F0AE), // Mint
    Color(0xFFFF5252), // Coral Red
  ];

  static const List<String> _quickEmojis = [
    '🔥',
    '🎉',
    '🚀',
    '💡',
    '🏆',
    '📍',
    '⏰',
    '🎟️',
    '💻',
    '🏃',
    '🎤',
    '✨',
    '💖',
    '🙌',
    '🎓',
    '📣',
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _textController.dispose();
    _textFocusNode.dispose();
    super.dispose();
  }

  void _openTextEditor({_CanvasTextItem? existing, bool openEmojis = false}) {
    setState(() {
      _isEditingText = true;
      _showEmojiTray = openEmojis;
      if (existing != null) {
        _editingTextId = existing.id;
        _textController.text = existing.text;
        _draftFontSize = existing.fontSize;
        _draftAlign = existing.textAlign;
        _draftColor = existing.color;
        _draftBgMode = existing.bgMode;
        _draftFontStyle = existing.fontStyle;
      } else {
        _editingTextId = null;
        _textController.clear();
        _draftFontSize = 18.0;
        _draftAlign = TextAlign.center;
        _draftColor = Colors.white;
        _draftBgMode = _TextBgMode.translucent;
        _draftFontStyle = _CanvasFontStyle.classic;
      }
    });

    if (!openEmojis) {
      Future.microtask(() => _textFocusNode.requestFocus());
    } else {
      _textFocusNode.unfocus();
    }
  }

  void _commitAndCloseTextEditor() {
    _textFocusNode.unfocus();
    final trimmed = _textController.text.trim();

    setState(() {
      if (trimmed.isEmpty) {
        if (_editingTextId != null) {
          _textItems.removeWhere((item) => item.id == _editingTextId);
        }
      } else if (_editingTextId != null) {
        final idx = _textItems.indexWhere((item) => item.id == _editingTextId);
        if (idx != -1) {
          _textItems[idx]
            ..text = trimmed
            ..fontSize = _draftFontSize
            ..textAlign = _draftAlign
            ..color = _draftColor
            ..bgMode = _draftBgMode
            ..fontStyle = _draftFontStyle;
        }
      } else {
        final spawnY = (0.34 + (_textItems.length * 0.11)).clamp(0.22, 0.74);
        _textItems.add(
          _CanvasTextItem(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            text: trimmed,
            offset: Offset(0.5, spawnY),
            fontSize: _draftFontSize,
            textAlign: _draftAlign,
            color: _draftColor,
            bgMode: _draftBgMode,
            fontStyle: _draftFontStyle,
          ),
        );
      }

      _editingTextId = null;
      _isEditingText = false;
      _showEmojiTray = false;
    });
  }

  void _insertEmoji(String emoji) {
    final text = _textController.text;
    final selection = _textController.selection;
    final insertAt = selection.isValid && selection.start >= 0
        ? selection.start
        : text.length;
    final updated = text.replaceRange(insertAt, insertAt, emoji);
    _textController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: insertAt + emoji.length),
    );
    setState(() {});
  }

  void _cycleAlign() {
    setState(() {
      if (_draftAlign == TextAlign.center) {
        _draftAlign = TextAlign.left;
      } else if (_draftAlign == TextAlign.left) {
        _draftAlign = TextAlign.right;
      } else {
        _draftAlign = TextAlign.center;
      }
    });
  }

  void _cycleBgMode() {
    setState(() {
      if (_draftBgMode == _TextBgMode.none) {
        _draftBgMode = _TextBgMode.solid;
      } else if (_draftBgMode == _TextBgMode.solid) {
        _draftBgMode = _TextBgMode.translucent;
      } else {
        _draftBgMode = _TextBgMode.none;
      }
    });
  }

  void _cycleFontStyle() {
    setState(() {
      const styles = _CanvasFontStyle.values;
      final nextIdx = (styles.indexOf(_draftFontStyle) + 1) % styles.length;
      _draftFontStyle = styles[nextIdx];
    });
  }

  String _fontStyleLabel(_CanvasFontStyle style) {
    switch (style) {
      case _CanvasFontStyle.classic:
        return 'Classic';
      case _CanvasFontStyle.headline:
        return 'STRONG';
      case _CanvasFontStyle.mono:
        return 'Mono';
      case _CanvasFontStyle.serif:
        return 'Serif';
    }
  }

  IconData _alignIcon() {
    switch (_draftAlign) {
      case TextAlign.left:
        return Icons.format_align_left_rounded;
      case TextAlign.right:
        return Icons.format_align_right_rounded;
      default:
        return Icons.format_align_center_rounded;
    }
  }

  Future<void> _openLinkStickerSheet({CanvasLinkStickerData? existing}) async {
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final urlCtrl = TextEditingController(text: existing?.targetUrl ?? '');
    final popupCtrl = TextEditingController(text: existing?.popupContent ?? '');
    String selectedType = existing?.type ?? 'registration_link';

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1B1F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final isPopup = selectedType == 'info_popup';
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(
                        isPopup
                            ? Icons.info_outline_rounded
                            : Icons.link_rounded,
                        color: Colors.cyanAccent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        existing == null
                            ? 'Add Interactive Sticker'
                            : 'Edit Interactive Sticker',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Attach clickable link buttons or info popups anywhere on your event poster.',
                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Registration Link'),
                        selected: selectedType == 'registration_link',
                        onSelected: (_) => setModalState(
                          () => selectedType = 'registration_link',
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Speaker Bio'),
                        selected: selectedType == 'speaker_bio',
                        onSelected: (_) => setModalState(
                          () => selectedType = 'speaker_bio',
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Product Link'),
                        selected: selectedType == 'product_link',
                        onSelected: (_) => setModalState(
                          () => selectedType = 'product_link',
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Info Popup'),
                        selected: selectedType == 'info_popup',
                        onSelected: (_) => setModalState(
                          () => selectedType = 'info_popup',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Button / Sticker Word',
                      labelStyle: const TextStyle(color: Colors.white70),
                      hintText: isPopup
                          ? 'e.g. Dress Code, Speaker Bio, Rules'
                          : 'e.g. Register Here, Join WhatsApp',
                      hintStyle: const TextStyle(color: Colors.white38),
                      prefixIcon: const Icon(
                        Icons.smart_button_rounded,
                        color: Colors.white70,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white24),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.cyanAccent),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (isPopup)
                    TextField(
                      controller: popupCtrl,
                      maxLines: 3,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Popup Details',
                        labelStyle: const TextStyle(color: Colors.white70),
                        hintText:
                            'Shown when students tap this sticker on the feed...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        prefixIcon: const Icon(
                          Icons.notes_rounded,
                          color: Colors.white70,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white24),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: Colors.cyanAccent),
                        ),
                      ),
                    )
                  else
                    TextField(
                      controller: urlCtrl,
                      keyboardType: TextInputType.url,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Destination URL',
                        labelStyle: const TextStyle(color: Colors.white70),
                        hintText: 'https://forms.gle/...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        prefixIcon: const Icon(
                          Icons.open_in_new_rounded,
                          color: Colors.white70,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white24),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: Colors.cyanAccent),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (existing != null)
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _linkStickers.removeWhere(
                                (s) => s.id == existing.id,
                              );
                            });
                            Navigator.pop(ctx, false);
                          },
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                          ),
                          label: const Text(
                            'Delete',
                            style: TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () {
                          final rawUrl = urlCtrl.text.trim();
                          final rawPopup = popupCtrl.text.trim();
                          if (isPopup && rawPopup.isEmpty) return;
                          if (!isPopup && rawUrl.isEmpty) return;

                          final normalizedUrl = isPopup
                              ? ''
                              : (rawUrl.startsWith('http://') ||
                                      rawUrl.startsWith('https://')
                                  ? rawUrl
                                  : 'https://$rawUrl');
                          final resolvedLabel = labelCtrl.text.trim().isEmpty
                              ? (isPopup ? 'More Info' : 'Open Link')
                              : labelCtrl.text.trim();

                          setState(() {
                            if (existing != null) {
                              final idx = _linkStickers.indexWhere(
                                (s) => s.id == existing.id,
                              );
                              if (idx != -1) {
                                _linkStickers[idx] =
                                    _linkStickers[idx].copyWith(
                                  type: selectedType,
                                  label: resolvedLabel,
                                  targetUrl: normalizedUrl,
                                  popupContent: isPopup ? rawPopup : '',
                                );
                              }
                            } else {
                              final spawnY =
                                  (0.60 + (_linkStickers.length * 0.09))
                                      .clamp(0.24, 0.80);
                              _linkStickers.add(
                                CanvasLinkStickerData(
                                  id: DateTime.now()
                                      .microsecondsSinceEpoch
                                      .toString(),
                                  type: selectedType,
                                  label: resolvedLabel,
                                  targetUrl: normalizedUrl,
                                  popupContent: isPopup ? rawPopup : '',
                                  posX: 0.5,
                                  posY: spawnY,
                                ),
                              );
                            }
                          });
                          Navigator.pop(ctx, true);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                        ),
                        child: Text(
                          existing == null ? 'Attach Sticker' : 'Save Changes',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    labelCtrl.dispose();
    urlCtrl.dispose();
    popupCtrl.dispose();
    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sticker attached! Tap to test, drag down to 🗑️ to remove.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleStickerTap(CanvasLinkStickerData sticker) async {
    if (sticker.isInfoPopup) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.info_outline_rounded),
              const SizedBox(width: 8),
              Expanded(child: Text(sticker.label)),
            ],
          ),
          content: Text(sticker.popupContent),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      return;
    }

    final uri = Uri.tryParse(sticker.targetUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Checks whether the user's finger is inside the bottom-center rubbish can hitbox.
  bool _isFingerOverTrash(Offset globalPointerPos, Size screenSize) {
    final trashCenter = Offset(screenSize.width * 0.5, screenSize.height - 64);
    return (globalPointerPos - trashCenter).distance <= 56.0;
  }

  void _updateTrashHover(bool hovering) {
    if (_isHoveringTrash != hovering) {
      if (hovering) {
        HapticFeedback.mediumImpact();
      }
      setState(() => _isHoveringTrash = hovering);
    }
  }

  void _proceedToNext() {
    final combinedDescription = _textItems
        .map((item) => item.text.trim())
        .where((t) => t.isNotEmpty)
        .join('\n');

    context.push(
      '/create-event',
      extra: EditorCanvasArgs(
        selectedMediaList: widget.selectedMediaList,
        initialDescription: combinedDescription,
        stickers: List<CanvasLinkStickerData>.from(_linkStickers),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaList = widget.selectedMediaList;
    final hasAnyOverlay = _textItems.isNotEmpty || _linkStickers.isNotEmpty;
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final canvasWidth = constraints.maxWidth;
            final canvasHeight = constraints.maxHeight;

            return Stack(
              fit: StackFit.expand,
              children: [
                // 1. Full-Screen Media Canvas
                GestureDetector(
                  onTap: () {
                    if (_isEditingText) {
                      _commitAndCloseTextEditor();
                    } else if (_textItems.isEmpty) {
                      _openTextEditor();
                    }
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: mediaList.isEmpty
                        ? const Center(
                            child: Text(
                              'No media selected',
                              style: TextStyle(color: Colors.white70),
                            ),
                          )
                        : PageView.builder(
                            controller: _pageController,
                            physics: _isEditingText
                                ? const NeverScrollableScrollPhysics()
                                : const BouncingScrollPhysics(),
                            itemCount: mediaList.length,
                            onPageChanged: (idx) {
                              setState(() => _currentSlide = idx);
                            },
                            itemBuilder: (context, index) {
                              return _buildMediaSlide(mediaList[index]);
                            },
                          ),
                  ),
                ),

                // 2. Top Story Progress Bars
                if (mediaList.length > 1)
                  Positioned(
                    top: 10,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: List.generate(mediaList.length, (i) {
                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: EdgeInsets.only(
                              right: i == mediaList.length - 1 ? 0 : 4,
                            ),
                            decoration: BoxDecoration(
                              color: i <= _currentSlide
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),

                // 3. Top Toolbar: Close, +Aa Text, Emoji, +Link/Popup Sticker, Next
                if (!_isEditingText)
                  Positioned(
                    top: mediaList.length > 1 ? 22 : 14,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: [
                        _circleToolButton(
                          icon: Icons.close_rounded,
                          tooltip: 'Back',
                          onTap: () => context.pop(),
                        ),
                        const Spacer(),
                        _circleToolButton(
                          label: '+Aa',
                          tooltip: 'Add Text Block',
                          isActive: _textItems.isNotEmpty,
                          onTap: () => _openTextEditor(openEmojis: false),
                        ),
                        const SizedBox(width: 8),
                        _circleToolButton(
                          icon: Icons.emoji_emotions_outlined,
                          tooltip: 'Add Emoji Text',
                          onTap: () => _openTextEditor(openEmojis: true),
                        ),
                        const SizedBox(width: 8),
                        _circleToolButton(
                          icon: Icons.add_link_rounded,
                          tooltip: 'Add Clickable Link or Info Sticker',
                          isActive: _linkStickers.isNotEmpty,
                          onTap: () => _openLinkStickerSheet(),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          onPressed: mediaList.isEmpty ? null : _proceedToNext,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Text(
                            'Next',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          label: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),

                // 4. Multiple Draggable, Scalable & Deletable Text Overlays
                if (!_isEditingText)
                  ..._textItems.map((item) {
                    final isThisTrashTarget = _isDraggingItem &&
                        _draggingItemId == item.id &&
                        _isHoveringTrash;

                    return Positioned(
                      key: ValueKey(item.id),
                      left: (item.offset.dx * canvasWidth) - 140,
                      top: (item.offset.dy * canvasHeight) - 36,
                      child: GestureDetector(
                        onTap: () => _openTextEditor(existing: item),
                        onScaleStart: (_) {
                          _gestureBaseFontSize = item.fontSize;
                          _gestureBaseRotation = item.rotation;
                          setState(() {
                            _isDraggingItem = true;
                            _draggingItemId = item.id;
                            _isHoveringTrash = false;
                          });
                        },
                        onScaleUpdate: (details) {
                          setState(() {
                            final dx = details.focalPointDelta.dx / canvasWidth;
                            final dy =
                                details.focalPointDelta.dy / canvasHeight;
                            item.offset = Offset(
                              (item.offset.dx + dx).clamp(0.10, 0.90),
                              (item.offset.dy + dy).clamp(0.10, 0.95),
                            );
                            if (details.scale != 1.0) {
                              item.fontSize =
                                  (_gestureBaseFontSize * details.scale)
                                      .clamp(12.0, 38.0);
                            }
                            if (details.rotation != 0.0) {
                              item.rotation =
                                  _gestureBaseRotation + details.rotation;
                            }
                          });
                          _updateTrashHover(
                            _isFingerOverTrash(details.focalPoint, screenSize),
                          );
                        },
                        onScaleEnd: (_) {
                          final shouldDelete =
                              _isHoveringTrash && _draggingItemId == item.id;
                          setState(() {
                            if (shouldDelete) {
                              _textItems.removeWhere((t) => t.id == item.id);
                              HapticFeedback.heavyImpact();
                            }
                            _isDraggingItem = false;
                            _draggingItemId = null;                            _isHoveringTrash = false;
                          });
                        },
                        child: Transform.rotate(
                          angle: item.rotation,
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 120),
                            scale: isThisTrashTarget ? 0.6 : 1.0,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 280),
                              child: _buildStyledTextPill(item),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),

                // 5. Multiple Draggable, Clickable & Deletable Link/Info Stickers
                if (!_isEditingText)
                  ..._linkStickers.map((sticker) {
                    final isThisTrashTarget = _isDraggingItem &&
                        _draggingItemId == sticker.id &&
                        _isHoveringTrash;

                    return Positioned(
                      key: ValueKey(sticker.id),
                      left: (sticker.posX * canvasWidth) - 105,
                      top: (sticker.posY * canvasHeight) - 22,
                      child: GestureDetector(
                        onTap: () => _handleStickerTap(sticker),
                        onLongPress: () =>
                            _openLinkStickerSheet(existing: sticker),
                        onPanStart: (_) {
                          setState(() {
                            _isDraggingItem = true;
                            _draggingItemId = sticker.id;
                            _isHoveringTrash = false;
                          });
                        },
                        onPanUpdate: (details) {
                          setState(() {
                            final dx = details.delta.dx / canvasWidth;
                            final dy = details.delta.dy / canvasHeight;
                            final nextPos = Offset(
                              (sticker.posX + dx).clamp(0.10, 0.90),
                              (sticker.posY + dy).clamp(0.10, 0.95),
                            );
                            final idx = _linkStickers
                                .indexWhere((s) => s.id == sticker.id);
                            if (idx != -1) {
                              _linkStickers[idx] = sticker.copyWith(
                                posX: nextPos.dx,
                                posY: nextPos.dy,
                              );
                            }
                          });
                          _updateTrashHover(
                            _isFingerOverTrash(
                              details.globalPosition,
                              screenSize,
                            ),
                          );
                        },
                        onPanEnd: (_) {
                          final shouldDelete = _isHoveringTrash &&
                              _draggingItemId == sticker.id;
                          setState(() {
                            if (shouldDelete) {
                              _linkStickers
                                  .removeWhere((s) => s.id == sticker.id);
                              HapticFeedback.heavyImpact();
                            }
                            _isDraggingItem = false;
                            _draggingItemId = null;
                            _isHoveringTrash = false;
                          });
                        },
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 120),
                          scale: isThisTrashTarget ? 0.6 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  sticker.isInfoPopup
                                      ? Icons.info_rounded
                                      : Icons.link_rounded,
                                  color: sticker.isInfoPopup
                                      ? const Color(0xFF4F0029)
                                      : const Color(0xFF0284C7),
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 165),
                                  child: Text(
                                    sticker.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: sticker.isInfoPopup
                                          ? const Color(0xFF4F0029)
                                          : const Color(0xFF0284C7),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  sticker.isInfoPopup
                                      ? Icons.touch_app_rounded
                                      : Icons.open_in_new_rounded,
                                  color: sticker.isInfoPopup
                                      ? const Color(0xFF4F0029)
                                      : const Color(0xFF0284C7),
                                  size: 13,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),

                // 6. Rubbish Can Drop Target (Appears while dragging any word or sticker)
                if (_isDraggingItem)
                  Positioned(
                    bottom: 24,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: _isHoveringTrash ? 70 : 54,
                        height: _isHoveringTrash ? 70 : 54,
                        decoration: BoxDecoration(
                          color: _isHoveringTrash
                              ? Colors.redAccent
                              : Colors.black.withValues(alpha: 0.76),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _isHoveringTrash
                                ? Colors.white
                                : Colors.white54,
                            width: _isHoveringTrash ? 2.5 : 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (_isHoveringTrash
                                      ? Colors.redAccent
                                      : Colors.black)
                                  .withValues(alpha: 0.5),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: Icon(
                          _isHoveringTrash
                              ? Icons.delete_forever_rounded
                              : Icons.delete_outline_rounded,
                          color: Colors.white,
                          size: _isHoveringTrash ? 32 : 26,
                        ),
                      ),
                    ),
                  ),

                // 7. Bottom Hint Pill
                if (!_isEditingText && !_isDraggingItem)
                  Positioned(
                    bottom: 22,
                    left: 16,
                    right: 16,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          hasAnyOverlay
                              ? 'Tap +Aa or 🔗 to add more • Drag onto 🗑️ to remove'
                              : 'Tap +Aa for words, 😊 for emojis, or 🔗 for links/info',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),

                // 8. Full Instagram-Style Text & Emoji Editing Overlay
                if (_isEditingText) _buildInstagramTextEditorOverlay(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildInstagramTextEditorOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.6),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                IconButton(
                  onPressed: _cycleAlign,
                  icon: Icon(_alignIcon(), color: Colors.white),
                  tooltip: 'Text alignment',
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: _cycleBgMode,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _draftBgMode == _TextBgMode.none
                          ? Colors.transparent
                          : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      'A',
                      style: TextStyle(
                        color: _draftBgMode == _TextBgMode.none
                            ? Colors.white
                            : Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _cycleFontStyle,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white38),
                    ),
                    child: Text(
                      _fontStyleLabel(_draftFontStyle),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: () {
                    setState(() {
                      _showEmojiTray = !_showEmojiTray;
                      if (_showEmojiTray) {
                        _textFocusNode.unfocus();
                      } else {
                        _textFocusNode.requestFocus();
                      }
                    });
                  },
                  icon: Icon(
                    _showEmojiTray
                        ? Icons.keyboard_rounded
                        : Icons.emoji_emotions_outlined,
                    color: _showEmojiTray ? Colors.amberAccent : Colors.white,
                  ),
                  tooltip: 'Toggle Emoji Tray',
                ),
                const Spacer(),
                TextButton(
                  onPressed: _commitAndCloseTextEditor,
                  child: const Text(
                    'Done',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                RotatedBox(
                  quarterTurns: 3,
                  child: SizedBox(
                    width: 180,
                    child: Slider(
                      value: _draftFontSize,
                      min: 12,
                      max: 38,
                      activeColor: Colors.white,
                      inactiveColor: Colors.white30,
                      onChanged: (val) => setState(() => _draftFontSize = val),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 28),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration:
                            _resolveDecoration(_draftBgMode, _draftColor),
                        child: TextField(
                          controller: _textController,
                          focusNode: _textFocusNode,
                          autofocus: !_showEmojiTray,
                          maxLines: 6,
                          minLines: 1,
                          textAlign: _draftAlign,
                          onChanged: (_) => setState(() {}),
                          style: _resolveTextStyle(
                            bgMode: _draftBgMode,
                            color: _draftColor,
                            fontSize: _draftFontSize,
                            fontStyle: _draftFontStyle,
                          ),
                          cursorColor: Colors.white,
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Write words or tap emojis...',
                            hintStyle: _resolveTextStyle(
                              bgMode: _draftBgMode,
                              color: _draftColor,
                              fontSize: _draftFontSize,
                              fontStyle: _draftFontStyle,
                            ).copyWith(
                              color: _resolveTextColor(_draftBgMode, _draftColor)
                                  .withValues(alpha: 0.5),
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
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: _quickEmojis.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final emoji = _quickEmojis[index];
                return InkWell(
                  onTap: () => _insertEmoji(emoji),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 20)),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 52,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: _igPalette.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final color = _igPalette[index];
                final isSelected = _draftColor == color;
                return GestureDetector(
                  onTap: () => setState(() => _draftColor = color),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: isSelected ? 34 : 28,
                    height: isSelected ? 34 : 28,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: isSelected ? 3 : 1.5,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Color _resolveTextColor(_TextBgMode mode, Color color) {
    if (mode == _TextBgMode.solid) {
      return color == Colors.white ? Colors.black : Colors.white;
    }
    return color;
  }

  BoxDecoration _resolveDecoration(_TextBgMode mode, Color color) {
    switch (mode) {
      case _TextBgMode.none:
        return const BoxDecoration();
      case _TextBgMode.solid:
        return BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        );
      case _TextBgMode.translucent:
        return BoxDecoration(
          color: Colors.black.withValues(alpha: 0.58),
          borderRadius: BorderRadius.circular(12),
        );
    }
  }

  TextStyle _resolveTextStyle({
    required _TextBgMode bgMode,
    required Color color,
    required double fontSize,
    required _CanvasFontStyle fontStyle,
  }) {
    String? fontFamily;
    FontWeight fontWeight = FontWeight.w700;
    double letterSpacing = 0.0;

    switch (fontStyle) {
      case _CanvasFontStyle.classic:
        fontWeight = FontWeight.w700;
        break;
      case _CanvasFontStyle.headline:
        fontWeight = FontWeight.w900;
        letterSpacing = 1.1;
        break;
      case _CanvasFontStyle.mono:
        fontFamily = 'monospace';
        fontWeight = FontWeight.w600;
        break;
      case _CanvasFontStyle.serif:
        fontFamily = 'serif';
        fontWeight = FontWeight.w700;
        break;
    }

    return TextStyle(
      color: _resolveTextColor(bgMode, color),
      fontSize: fontSize,
      fontFamily: fontFamily,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: 1.3,
      shadows: bgMode == _TextBgMode.none
          ? const [
              Shadow(
                color: Colors.black87,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ]
          : null,
    );
  }

  Widget _buildStyledTextPill(_CanvasTextItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: _resolveDecoration(item.bgMode, item.color),
      child: Text(
        item.text,
        textAlign: item.textAlign,
        style: _resolveTextStyle(
          bgMode: item.bgMode,
          color: item.color,
          fontSize: item.fontSize,
          fontStyle: item.fontStyle,
        ),
      ),
    );
  }

  Widget _circleToolButton({
    IconData? icon,
    String? label,
    bool isActive = false,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 42,
          height: 40,
          decoration: BoxDecoration(
            color: isActive
                ? Colors.cyanAccent.withValues(alpha: 0.25)
                : Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? Colors.cyanAccent
                  : Colors.white.withValues(alpha: 0.22),
            ),
          ),
          alignment: Alignment.center,
          child: label != null
              ? Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                )
              : Icon(
                  icon,
                  color: isActive ? Colors.cyanAccent : Colors.white,
                  size: 20,
                ),
        ),
      ),
    );
  }

  Widget _buildMediaSlide(PickedMediaResult media) {
    if (media.type == PickedMediaType.image) {
      return Container(
        color: Colors.black,
        child: kIsWeb
            ? Image.network(media.file.path, fit: BoxFit.contain)
            : Image.file(File(media.file.path), fit: BoxFit.contain),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2B0017), Color(0xFF121212)],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 48,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                media.file.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
