import 'dart:typed_data';

/// The small binary files the app keeps. Every call is synchronous, so a move
/// is saved before the next one can be made.
abstract interface class Files {
  Uint8List? read(String name);

  /// Replaces the whole file in one step.
  void write(String name, Uint8List bytes);

  /// With [flush], returns only once the bytes are safely on the disk.
  void append(String name, Uint8List bytes, {bool flush = false});
  void delete(String name);

  /// Names inside [folder], last changed first.
  List<String> list(String folder);

  /// Lets go of whatever [append] keeps open.
  void close();
}

/// Keeps nothing; used when a browser refuses storage, and by tests.
class MemoryFiles implements Files {
  final _files = <String, Uint8List>{}; // in order of last change

  @override
  Uint8List? read(String name) => _files[name];

  @override
  void write(String name, Uint8List bytes) {
    _files.remove(name);
    _files[name] = Uint8List.fromList(bytes);
  }

  @override
  void append(String name, Uint8List bytes, {bool flush = false}) =>
      write(name, joinBytes(_files[name], bytes));

  @override
  void delete(String name) => _files.remove(name);

  @override
  List<String> list(String folder) => [
    for (final name in _files.keys.toList().reversed)
      if (name.startsWith('$folder/')) name.substring(folder.length + 1),
  ];

  @override
  void close() {}
}

Uint8List joinBytes(Uint8List? a, Uint8List b) =>
    (BytesBuilder(copy: false)
          ..add(a ?? Uint8List(0))
          ..add(b))
        .takeBytes();
