import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../base/app.dart';
import '../base/backend.dart';
import '../base/format.dart';
import '../base/json.dart';
import '../base/theme.dart';
import 'basics.dart';
import 'pages.dart';

final _random = Random.secure();

/// Names one attempt at sending something, so trying again never sends it twice.
String newKey() => List.generate(32, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[_random.nextInt(36)]).join();

const _types = {
  'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp', 'heic': 'image/heic', 'heif': 'image/heif',
  'mp4': 'video/mp4', 'mov': 'video/quicktime', 'webm': 'video/webm', 'pdf': 'application/pdf',
};
String? typeOfFile(String name) => _types[name.split('.').last.toLowerCase()];

/// What may be attached in one place. The website checks all of it again.
enum Allowed {
  /// A request's photos and videos.
  media,
  photosAndPdfs,
  photos;

  String? problem(String? type, int bytes, Translate t) {
    const mb = 1024 * 1024;
    final ok = switch (this) {
      Allowed.media => type != null && type != 'application/pdf',
      Allowed.photosAndPdfs => const {'image/jpeg', 'image/png', 'image/webp', 'application/pdf'}.contains(type),
      Allowed.photos => const {'image/jpeg', 'image/png', 'image/webp'}.contains(type),
    };
    if (!ok) {
      return t(switch (this) {
        Allowed.media => 'Use a JPG, PNG, WebP or HEIC photo, or an MP4, MOV or WebM video.',
        Allowed.photosAndPdfs => 'Attach JPG, PNG or WebP photos, or PDF files.',
        Allowed.photos => 'Attach JPG, PNG or WebP photos.',
      });
    }
    if (bytes <= 0) return t('This file is empty.');
    if (type!.startsWith('video/')) return bytes > 50 * mb ? t('Videos must be 50 MB or smaller.') : null;
    if (bytes > 10 * mb) return t(this == Allowed.media ? 'Photos must be 10 MB or smaller.' : 'Files must be 10 MB or smaller.');
    return null;
  }
}

typedef Translate = String Function(String text, [Map<String, Object>? values]);

class Attached {
  Attached({required this.file, required this.name, required this.type, required this.bytes, required this.path, this.tag});
  final File file;
  final String name, type, path;
  final int bytes;

  /// "before" or "after", for photos of finished work.
  final String? tag;
  double progress = 0;
  bool sent = false, failed = false;
  Upload? upload;
}

/// "My certificate (1).pdf" as "My-certificate-1-.pdf", the way the website stores it. The names phones make up for photos say nothing, so those become "photo.jpg".
String storedName(String name, String ending) {
  if (RegExp(r'^(image_picker|scaled_|\d+\.)').hasMatch(name)) return 'photo.$ending';
  final safe = name.replaceAll(RegExp(r'[^\w.-]+'), '-').replaceAll(RegExp('-+'), '-');
  final short = safe.length > 80 ? safe.substring(safe.length - 80) : safe;
  // A name in Sinhala or Tamil has nothing left by now.
  return RegExp(r'^[-_.]*\.').hasMatch(short) ? 'document.$ending' : short;
}

/// Files on their way to the person's own draft folder. The website copies them where they belong once the form is sent.
class Uploads extends ChangeNotifier {
  Uploads({required this.backend, required this.folder, required this.max, this.allowed = Allowed.photosAndPdfs, this.maxVideos = 2, this.named = false});

  final Backend backend;

  /// "messageDrafts/{uid}/{key}"
  final String Function() folder;
  final int max, maxVideos;
  final Allowed allowed;

  /// Whether the stored file keeps its own name, for the files the website lists by the name they are stored under.
  final bool named;

  final List<Attached> items = [];
  String? problem;

  bool get busy => items.any((i) => !i.sent && !i.failed);
  bool get failed => items.any((i) => i.failed);

  /// As the website's forms expect them.
  List<Json> get values => [for (final i in items) if (i.sent) {'storagePath': i.path, 'name': i.name, 'contentType': i.type, 'sizeBytes': i.bytes, if (i.tag != null) 'kind': i.tag}];

  Future<void> add(List<({File file, String name})> picked, Translate t, {String? tag}) async {
    problem = null;
    for (final p in picked) {
      if (items.length >= max) {
        problem = t('Attach up to {max} files', {'max': max});
        break;
      }
      final type = typeOfFile(p.name) ?? typeOfFile(p.file.path);
      final bytes = await p.file.length();
      problem = allowed.problem(type, bytes, t);
      if (problem == null && type!.startsWith('video/') && items.where((i) => i.type.startsWith('video/')).length >= maxVideos) problem = t('Attach up to {max} videos', {'max': maxVideos});
      if (problem != null) continue;
      final ending = type!.split('/').last.replaceAll('quicktime', 'mov');
      final name = p.name.length > 120 ? p.name.substring(p.name.length - 120) : p.name;
      final item = Attached(file: p.file, name: name, type: type, bytes: bytes, path: '${folder()}/${named ? '${DateTime.now().millisecondsSinceEpoch + items.length}-${storedName(name, ending)}' : '${newKey()}.$ending'}', tag: tag);
      items.add(item);
      unawaited(_send(item));
    }
    notifyListeners();
  }

  Future<void> _send(Attached item) async {
    item
      ..failed = false
      ..progress = 0;
    StreamSubscription<double>? progress;
    try {
      final upload = item.upload = backend.upload(item.path, item.file, item.type);
      progress = upload.progress.listen((p) {
        item.progress = p;
        notifyListeners();
      });
      await upload.done;
      item.sent = true;
    } catch (_) {
      item.failed = true;
    } finally {
      await progress?.cancel();
      if (!_disposed) notifyListeners();
    }
  }

  void retry(Attached item) {
    unawaited(_send(item));
    notifyListeners();
  }

  void remove(Attached item) {
    if (!item.sent) unawaited(item.upload?.cancel().catchError((_) {}));
    items.remove(item);
    problem = null;
    notifyListeners();
  }

  void clear() {
    items.clear();
    problem = null;
    notifyListeners();
  }

  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() => _disposed ? null : super.notifyListeners();
}

/// Asks where from (camera, photos, files) and returns what was picked.
Future<List<({File file, String name})>> pickFiles(BuildContext context, {Allowed allowed = Allowed.photosAndPdfs, bool several = true}) async {
  final t = context.appNow.t;
  final from = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    builder: (context) => Column(mainAxisSize: MainAxisSize.min, children: [
      for (final (key, icon, label) in [
        ('camera', LucideIcons.camera, 'Take a photo'),
        if (allowed == Allowed.media) ('video', LucideIcons.video, 'Record a video'),
        ('gallery', LucideIcons.images, allowed == Allowed.media ? 'Choose photos or videos' : 'Choose photos'),
        if (allowed == Allowed.photosAndPdfs) ('files', LucideIcons.fileText, 'Choose a PDF or file'),
      ])
        ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2), leading: Icon(icon, color: context.c.primary), title: Text(t(label), style: context.text.titleMedium), onTap: () => Navigator.pop(context, key)),
      const SizedBox(height: 12),
    ]),
  );
  if (from == null) return const [];
  try {
    final picker = ImagePicker();
    // Phones save photos as HEIC, and larger than anyone needs: they arrive as JPG at a sensible size.
    final photo = (maxWidth: 2400.0, maxHeight: 2400.0, imageQuality: 88);
    final picked = switch (from) {
      'camera' => [await picker.pickImage(source: ImageSource.camera, maxWidth: photo.maxWidth, maxHeight: photo.maxHeight, imageQuality: photo.imageQuality)],
      'video' => [await picker.pickVideo(source: ImageSource.camera, maxDuration: const Duration(seconds: 60))],
      'gallery' when allowed == Allowed.media => await picker.pickMultipleMedia(maxWidth: photo.maxWidth, maxHeight: photo.maxHeight, imageQuality: photo.imageQuality),
      'gallery' when several => await picker.pickMultiImage(maxWidth: photo.maxWidth, maxHeight: photo.maxHeight, imageQuality: photo.imageQuality),
      'gallery' => [await picker.pickImage(source: ImageSource.gallery, maxWidth: photo.maxWidth, maxHeight: photo.maxHeight, imageQuality: photo.imageQuality)],
      _ => [for (final f in await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'])) await _onDisk(f)],
    };
    return [for (final f in picked.nonNulls) (file: File(f.path), name: f.name)];
  } on Exception catch (e) {
    debugPrint('[files] $e');
    if (context.mounted) say(context, t("Handy Ceylon can't open your camera or photos. Allow it in your phone's settings."));
    return const [];
  }
}

/// Android can hand over a file without a place on disk, such as one in Drive: it is copied first.
Future<XFile> _onDisk(PlatformFile f) async {
  if (f.path != null) return XFile(f.path!, name: f.name);
  final file = File('${(await getTemporaryDirectory()).path}/${newKey()}.${f.extension ?? ''}');
  await file.writeAsBytes(await f.readAsBytes());
  return XFile(file.path, name: f.name);
}

/// The attached files as tiles, with one to add more.
class UploadTiles extends StatelessWidget {
  const UploadTiles({super.key, required this.uploads, this.tag, this.enabled = true, this.size = 96});
  final Uploads uploads;
  final String? tag;
  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: uploads,
        builder: (context, _) {
          final c = context.c;
          final shown = uploads.items.where((i) => tag == null || i.tag == tag);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final item in shown) _tile(context, item),
              if (enabled && uploads.items.length < uploads.max)
                Semantics(
                  button: true,
                  child: CustomPaint(
                    foregroundPainter: _Dashes(c.input),
                    child: Material(
                      color: c.card,
                      borderRadius: BorderRadius.circular(Corners.medium),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () async {
                          FocusScope.of(context).unfocus();
                          final picked = await pickFiles(context, allowed: uploads.allowed);
                          if (context.mounted) await uploads.add(picked, context.appNow.t.call, tag: tag);
                        },
                        child: SizedBox.square(
                          dimension: size,
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(LucideIcons.imagePlus, color: c.primary, size: 24),
                            const SizedBox(height: 5),
                            Text(context.t('Add#photo'), style: context.text.titleSmall!.copyWith(color: c.primary)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
            if (uploads.problem != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(uploads.problem!, style: context.text.bodySmall!.copyWith(color: c.destructive))),
          ]);
        },
      );

  Widget _tile(BuildContext context, Attached item) {
    final c = context.c;
    return SizedBox.square(
      dimension: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Corners.medium),
            child: item.type.startsWith('image/')
                ? Image.file(item.file, fit: BoxFit.cover, cacheWidth: 300, errorBuilder: (_, _, _) => _fileTile(context, item))
                : _fileTile(context, item),
          ),
        ),
        if (!item.sent && !item.failed)
          Positioned(left: 10, right: 10, bottom: 10, child: ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: item.progress == 0 ? null : item.progress, minHeight: 5, backgroundColor: Colors.white70))),
        if (item.failed)
          Positioned.fill(
            child: Material(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(Corners.medium),
              child: InkWell(
                onTap: () => uploads.retry(item),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(LucideIcons.rotateCw, color: Colors.white, size: 20),
                  Text(context.t('Try again'), style: context.text.labelSmall!.copyWith(color: Colors.white), textAlign: TextAlign.center),
                ]),
              ),
            ),
          ),
        Positioned(
          top: -9,
          right: -9,
          child: RoundButton(LucideIcons.x, size: 30, label: context.t('Remove {name}', {'name': item.name}), back: c.navy.withValues(alpha: 0.85), front: Colors.white, onPressed: enabled ? () => uploads.remove(item) : null),
        ),
      ]),
    );
  }

  Widget _fileTile(BuildContext context, Attached item) => Container(
        color: context.c.muted,
        padding: const EdgeInsets.all(8),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(item.type.startsWith('video/') ? LucideIcons.video : LucideIcons.fileText, color: context.c.mutedForeground),
          const SizedBox(height: 4),
          Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: context.text.labelSmall),
        ]),
      );
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.75), const Radius.circular(Corners.medium)));
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final part in outline.computeMetrics()) {
      for (var at = 0.0; at < part.length; at += 9) {
        canvas.drawPath(part.extractPath(at, at + 5), line);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// A picture that opens large when tapped. Those behind the website's own addresses are asked for with the person's token.
class Picture extends StatefulWidget {
  const Picture(this.address, {super.key, this.size = 96, this.name = '', this.gallery, this.large = false, this.meanwhile});
  final String address, name;
  final double size;

  /// The other pictures beside it, to swipe through.
  final List<String>? gallery;
  final bool large;

  /// The same picture on this phone, shown until the website's arrives.
  final File? meanwhile;
  @override
  State<Picture> createState() => _PictureState();
}

class _PictureState extends State<Picture> {
  late final bool _own = widget.address.startsWith('/');
  Map<String, String>? _headers;

  @override
  void initState() {
    super.initState();
    if (_own) unawaited(context.appNow.api.headers().then((h) => mounted ? setState(() => _headers = h) : null, onError: (_) {}));
  }

  @override
  Widget build(BuildContext context) {
    final blank = ColoredBox(color: widget.large ? Colors.black : context.c.muted);
    final waiting = widget.meanwhile == null ? blank : Image.file(widget.meanwhile!, fit: BoxFit.cover, cacheWidth: (widget.size * 3).round(), errorBuilder: (_, _, _) => blank);
    final image = _own && _headers == null
        ? waiting
        : Image.network(
            _own ? context.app.api.file(widget.address).toString() : widget.address,
            headers: _headers,
            fit: widget.large ? BoxFit.contain : BoxFit.cover,
            cacheWidth: widget.large ? null : (widget.size * 3).round(),
            frameBuilder: (_, image, frame, now) => frame == null && !now ? (widget.large ? const Center(child: CircularProgressIndicator()) : waiting) : image,
            errorBuilder: (_, _, _) => Center(child: Icon(LucideIcons.imageOff, color: context.c.mutedForeground)),
          );
    if (widget.large) return image;
    final all = widget.gallery ?? [widget.address];
    return Semantics(
      button: true,
      label: widget.name,
      child: GestureDetector(
        onTap: () => open(context, PictureViewer(all, start: all.indexOf(widget.address)), modal: true),
        child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox.square(dimension: widget.size, child: image)),
      ),
    );
  }
}

class PictureViewer extends StatelessWidget {
  const PictureViewer(this.addresses, {super.key, this.start = 0});
  final List<String> addresses;
  final int start;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          PageView(
            controller: PageController(initialPage: max(0, start)),
            children: [for (final a in addresses) InteractiveViewer(maxScale: 5, child: Center(child: Picture(a, large: true)))],
          ),
          SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: RoundButton(LucideIcons.x, label: context.t('Close'), back: Colors.white24, front: Colors.white, onPressed: () => Navigator.pop(context)))),
        ]),
      );
}

/// Files that came with a message, a support case or finished work: pictures as tiles, documents by name.
class FilesView extends StatelessWidget {
  const FilesView(this.files, {super.key, this.size = 96, this.meanwhile = const []});
  final List<Json> files;
  final double size;

  /// The same files on this phone, in the same order.
  final List<File> meanwhile;

  @override
  Widget build(BuildContext context) {
    final pictures = [for (final f in files) if (f.str('contentType').startsWith('image/')) f.str('href')];
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final (i, f) in files.indexed)
        if (f.str('contentType').startsWith('image/'))
          Picture(f.str('href'), size: size, name: f.str('name'), gallery: pictures, meanwhile: meanwhile.elementAtOrNull(i))
        else
          FileButton(name: f.str('name'), detail: formatBytes(f.whole('sizeBytes')), href: f.str('href')),
    ]);
  }
}

/// Downloads a document and opens it in the phone's own viewer.
class FileButton extends StatefulWidget {
  const FileButton({super.key, required this.name, this.detail, required this.href, this.onRemove});
  final String name, href;
  final String? detail;
  final VoidCallback? onRemove;
  @override
  State<FileButton> createState() => _FileButtonState();
}

class _FileButtonState extends State<FileButton> {
  bool _busy = false;

  Future<void> _open() async {
    setState(() => _busy = true);
    final app = context.appNow;
    try {
      final folder = await Directory('${(await getTemporaryDirectory()).path}/${newKey()}').create();
      final file = File('${folder.path}/${widget.name.replaceAll(RegExp(r'[^\w\s.()-]', unicode: true), '_')}');
      await app.api.download(widget.href, file);
      final opened = await OpenFilex.open(file.path);
      if (opened.type != ResultType.done && mounted) say(context, app.t("Your phone has no app that opens this file."));
    } on Exception {
      if (mounted) say(context, app.t('Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Panel(
        onTap: _busy ? null : _open,
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(LucideIcons.fileText, size: 20, color: context.c.primary),
          const SizedBox(width: 10),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.name, style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (widget.detail != null) Text(widget.detail!, style: context.text.bodySmall),
            ]),
          ),
          if (widget.onRemove != null) RoundButton(LucideIcons.trash2, size: 36, label: context.t('Remove {name}', {'name': widget.name}), onPressed: widget.onRemove, front: context.c.destructive),
        ]),
      );
}

/// Move and zoom a photo inside the circle, then keep what's in it.
class PhotoCropper extends StatefulWidget {
  const PhotoCropper(this.file, {super.key});
  final File file;
  @override
  State<PhotoCropper> createState() => _PhotoCropperState();
}

class _PhotoCropperState extends State<PhotoCropper> {
  final _cut = GlobalKey();
  final _view = TransformationController();
  ui.Image? _image;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      final image = await decodeImageFromList(await widget.file.readAsBytes());
      if (mounted) setState(() => _image = image);
    } catch (_) {
      if (mounted) {
        say(context, context.appNow.t('Something went wrong. Please try again.'));
        Navigator.pop(context);
      }
    }
  }

  Future<void> _keep(double side) async {
    setState(() => _busy = true);
    final box = _cut.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 640 / side);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('${(await getTemporaryDirectory()).path}/${newKey()}.png');
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    if (mounted) Navigator.pop(context, file);
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SubPage(
        title: context.t('Position your photo'),
        close: true,
        bottom: BottomBar(child: Builder(builder: (context) => HandyButton(context.t('Use this photo'), busy: _busy, onPressed: _image == null ? null : () => _keep(_side(context))))),
        body: Center(
          child: Builder(builder: (context) {
            final side = _side(context), image = _image;
            if (image == null) return const CircularProgressIndicator();
            final scale = max(side / image.width, side / image.height);
            return Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox.square(
                dimension: side,
                child: Stack(children: [
                  RepaintBoundary(
                    key: _cut,
                    child: ClipRect(
                      child: InteractiveViewer(
                        transformationController: _view,
                        constrained: false,
                        minScale: 1,
                        maxScale: 5,
                        child: SizedBox(width: image.width * scale, height: image.height * scale, child: RawImage(image: image, fit: BoxFit.fill)),
                      ),
                    ),
                  ),
                  IgnorePointer(child: CustomPaint(size: Size.square(side), painter: _Circle(context.c.background.withValues(alpha: 0.72)))),
                ]),
              ),
              gap16,
              Text(context.t('Drag to move, and pinch to zoom.'), style: context.text.bodySmall),
            ]);
          }),
        ),
      );

  double _side(BuildContext context) => min(MediaQuery.sizeOf(context).width - 40, 420);
}

class _Circle extends CustomPainter {
  const _Circle(this.shade);
  final Color shade;
  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRect(all), Path()..addOval(all.deflate(2))), Paint()..color = shade);
    canvas.drawOval(all.deflate(2), Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_Circle old) => old.shade != shade;
}
