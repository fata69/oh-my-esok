part of 'wallet_deck.dart';

CardFinish _finish(BuildContext context, Account account) => WalletArt.of(
  account,
  context.watch<SettingsStore?>()?.walletArt(account.id),
).finish;

String? _photoPath(String? selection) =>
    selection != null && selection.startsWith('photo:')
    ? selection.substring(6)
    : null;

Future<String?> _choosePhoto() async {
  final image = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 2048,
    maxHeight: 2048,
    requestFullMetadata: false,
  );
  if (image == null) return null;
  // Persist just the center crop. Discard camera metadata and the full source.
  final codec = await ui.instantiateImageCodec(await image.readAsBytes());
  try {
    final source = (await codec.getNextFrame()).image;
    try {
      const w = 1024, h = 646;
      final from = Size(source.width.toDouble(), source.height.toDouble());
      const to = Size(1024, 646);
      final fit = applyBoxFit(BoxFit.cover, from, to);
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawImageRect(
        source,
        Alignment.center.inscribe(fit.source, Offset.zero & from),
        Offset.zero & to,
        Paint()..filterQuality = FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      try {
        final crop = await picture.toImage(w, h);
        try {
          final bytes = await crop.toByteData(format: ui.ImageByteFormat.png);
          final dir = await getApplicationSupportDirectory();
          final target = File('${dir.path}/wallet-${const Uuid().v4()}.png');
          await target.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
          return 'photo:${target.path}';
        } finally {
          crop.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      source.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<void> _removePhoto(String? selection) async {
  final path = _photoPath(selection);
  if (path == null) return;
  final dir = await getApplicationSupportDirectory();
  final file = File(path);
  if (file.parent.path == dir.path &&
      RegExp(r'^wallet-[a-f0-9-]{36}\.png$')
          .hasMatch(file.uri.pathSegments.last)) {
    try {
      await file.delete();
    } on FileSystemException {
      /* Already removed or unavailable. */
    }
  }
}

class _PhotoFace extends StatelessWidget {
  const _PhotoFace({required this.path, required this.child});
  final String path;
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ColoredBox(
        color: const Color(0xff182339),
        child: Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: 1024,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xab000000), Color(0x22000000), Color(0xbd000000)],
            stops: [.12, .44, .89],
          ),
        ),
      ),
      child,
    ],
  );
}

Future<void> _quickEntry(
  BuildContext context,
  Account account,
  MoneyStore store,
) async {
  final date = await Navigator.of(context).push<String>(
    EsokMotion.route<String>((_) => TxEditorPage(initialAccountId: account.id)),
  );
  if (date != null) await store.setMonth(DateTime.parse(date));
}
