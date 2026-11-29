import 'package:flutter/material.dart';

import '../../data/models/playlist.dart';

/// Prompts the user to enter or edit a playlist name and returns the trimmed value.
Future<String?> showPlaylistNameDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initialValue = '',
  String hintText = 'Playlist name',
  bool autofocus = true,
}) {
  return showDialog<String>(
    context: context,
    builder:
        (context) => _PlaylistNameDialog(
          title: title,
          confirmLabel: confirmLabel,
          initialValue: initialValue,
          hintText: hintText,
          autofocus: autofocus,
        ),
  );
}

/// Shows a bottom sheet to pick an existing playlist or create a new one.
Future<int?> showPlaylistPickerSheet(
  BuildContext context, {
  required List<Playlist> playlists,
  required Future<int?> Function() onCreateAndSelect,
  bool useRootNavigator = false,
}) {
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    useRootNavigator: useRootNavigator,
    builder:
        (sheetContext) => _PlaylistPickerSheet(
          playlists: playlists,
          onCreateAndSelect: onCreateAndSelect,
        ),
  );
}

class _PlaylistNameDialog extends StatefulWidget {
  const _PlaylistNameDialog({
    required this.title,
    required this.confirmLabel,
    required this.initialValue,
    required this.hintText,
    required this.autofocus,
  });

  final String title;
  final String confirmLabel;
  final String initialValue;
  final String hintText;
  final bool autofocus;

  @override
  State<_PlaylistNameDialog> createState() => _PlaylistNameDialogState();
}

class _PlaylistNameDialogState extends State<_PlaylistNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: widget.autofocus,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(hintText: widget.hintText),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

class _PlaylistPickerSheet extends StatelessWidget {
  const _PlaylistPickerSheet({
    required this.playlists,
    required this.onCreateAndSelect,
  });

  final List<Playlist> playlists;
  final Future<int?> Function() onCreateAndSelect;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Text(
              'Add to playlist',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          ...playlists.map(
            (playlist) => ListTile(
              leading: const Icon(Icons.queue_music_rounded),
              title: Text(playlist.name),
              subtitle: Text('${playlist.songIds.length} songs'),
              onTap: () => Navigator.of(context).pop(playlist.id),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add_rounded),
            title: const Text('Create playlist'),
            onTap: () async {
              final createdId = await onCreateAndSelect();
              if (context.mounted) {
                Navigator.of(context).pop(createdId);
              }
            },
          ),
        ],
      ),
    );
  }
}
