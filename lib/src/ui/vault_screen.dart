import 'package:flutter/material.dart';
import '../api/filebrowser_client.dart';

Future<List<String>?> _credentials(BuildContext context, {required bool create}) async {
  String name = '', password = '', confirmation = '';
  return showDialog<List<String>>(context: context, builder: (ctx) => AlertDialog(
    title: Text(create ? 'Защищённая папка' : 'Открыть папку'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      if (create) TextField(decoration: const InputDecoration(labelText: 'Название'), onChanged: (v) => name = v),
      TextField(obscureText: true, autocorrect: false, enableSuggestions: false,
        decoration: const InputDecoration(labelText: 'Пароль'), onChanged: (v) => password = v),
      if (create) TextField(obscureText: true, autocorrect: false, enableSuggestions: false,
        decoration: const InputDecoration(labelText: 'Повторите пароль'), onChanged: (v) => confirmation = v),
    ]), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
      FilledButton(onPressed: () {
        if (password.isEmpty || (create && (name.trim().isEmpty || password != confirmation))) return;
        Navigator.pop(ctx, [name.trim(), password]);
      }, child: Text(create ? 'Создать' : 'Открыть'))]));
}

Future<bool> createFamilyVault(BuildContext context, FileBrowserClient client, String parent) async {
  final values = await _credentials(context, create: true);
  if (values == null || !context.mounted) return false;
  try { await client.createVault(parent, values[0], values[1]); return true; }
  catch (_) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось создать защищённую папку'))); return false; }
}

Future<void> openFamilyVault(BuildContext context, FileBrowserClient client, Map<String, dynamic> vault) async {
  final values = await _credentials(context, create: false);
  if (values == null || !context.mounted) return;
  final id = vault['id'] as String;
  try { await client.vaultCommand(id, 'unlock', password: values[1]); }
  catch (_) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось открыть папку'))); return; }
  try {
    if (context.mounted) await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _VaultScreen(client: client, id: id, name: vault['name'] as String)));
  } finally {
    try { await client.vaultCommand(id, 'lock'); }
    catch (_) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Блокировка не подтверждена сервером. Заблокируйте папку через веб-интерфейс.'))); }
  }
}

class _VaultScreen extends StatefulWidget {
  const _VaultScreen({required this.client, required this.id, required this.name});
  final FileBrowserClient client;
  final String id, name;
  @override State<_VaultScreen> createState() => _VaultScreenState();
}
class _VaultScreenState extends State<_VaultScreen> {
  final List<String> _parts = [];
  late Future<List<Map<String, dynamic>>> _files;
  @override void initState() { super.initState(); _load(); }
  void _load() { _files = widget.client.vaultFiles(widget.id, _parts.isEmpty ? '.' : _parts.join('/')); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.name), actions: [IconButton(icon: const Icon(Icons.lock), tooltip: 'Заблокировать', onPressed: () => Navigator.pop(context))]),
    body: FutureBuilder<List<Map<String, dynamic>>>(future: _files, builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snap.hasError) return const Center(child: Text('Не удалось получить содержимое'));
      return ListView(children: [
        if (_parts.isNotEmpty) ListTile(leading: const Icon(Icons.arrow_upward), title: const Text('Назад'), onTap: () => setState(() { _parts.removeLast(); _load(); })),
        for (final item in snap.data ?? <Map<String, dynamic>>[]) ListTile(leading: Icon(item['isDir'] == true ? Icons.folder : Icons.insert_drive_file), title: Text(item['name'] as String),
          onTap: item['isDir'] == true ? () => setState(() { _parts.add(item['name'] as String); _load(); }) : null),
      ]);
    }));
}
