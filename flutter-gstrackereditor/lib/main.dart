import 'dart:io';

import 'package:dartx/dartx_io.dart';
import 'package:data_editor/configs.dart';
import 'package:data_editor/db/database.dart';
import 'package:data_editor/db/external/external_importer.dart';
import 'package:data_editor/screens/info_screen.dart';
import 'package:data_editor/style/style.dart';
import 'package:data_editor/style/utils.dart';
import 'package:data_editor/widgets/busy_widget.dart';
import 'package:data_editor/widgets/gs_grid_view.dart';
import 'package:data_editor/widgets/gs_progress_indicator.dart';
import 'package:data_editor/widgets/mouse_listener.dart';
import 'package:data_editor/widgets/text_style_parser.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

void main() {
  Database.i.init();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  final _navKey = GlobalKey<NavigatorState>();

  MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Data Editor',
      theme: ThemeData(
        fontFamily: 'Comfortaa',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF151515),
          surfaceTintColor: Colors.transparent,
        ),
        actionIconTheme: ActionIconThemeData(
          backButtonIconBuilder: (context) => Icon(Icons.chevron_left_rounded),
        ),
        colorScheme: ColorScheme.fromSwatch(
          primarySwatch: Colors.teal,
          brightness: Brightness.dark,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Colors.teal,
          foregroundColor: Colors.black,
        ),
        dialogTheme: DialogThemeData(backgroundColor: Color(0xFF424242)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {PointerDeviceKind.mouse},
        scrollbars: false,
        physics: const BouncingScrollPhysics(
          decelerationRate: ScrollDecelerationRate.fast,
        ),
      ),
      home: const Home(),
      navigatorKey: _navKey,
      builder: (context, child) {
        return MouseListener(
          onButtonDown: (button) {
            if (button != MouseButton.back) return;
            _navKey.currentState?.maybePop();
          },
          child: child,
        );
      },
    );
  }
}

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Data Editor'),
        actions: [
          if (kDebugMode) ...[
            BusyWidget(
              message: 'Prune Invalid Images.',
              icon: Icons.delete_outline_rounded,
              onPressed: () => _onPruneImages(context),
            ),
            const SizedBox(width: 8),
          ],
          BusyWidget(
            message: 'Import Achievements from Paimon.moe',
            icon: Icons.download_rounded,
            onPressed: () => _onImportAchievements(context),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => context.pushWidget(const InfoScreen()),
          ),
          const SizedBox(width: 8),
          BusyWidget(
            message: 'Save',
            icon: Icons.save_rounded,
            onPressed: Database.i.save,
          ),
        ],
      ),
      body: FutureBuilder(
        future: Database.i.load(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Container(
              padding: const EdgeInsets.all(8),
              alignment: Alignment.center,
              child: Text(snapshot.error.toString()),
            );
          }

          if (snapshot.connectionState != ConnectionState.done) {
            return Container(
              decoration: GsStyle.kMainDecoration,
              child: const Center(child: GsProgressIndicator()),
            );
          }

          return StreamBuilder(
            stream: Database.i.modified,
            builder: (context, snapshot) {
              return GsGridView(
                children: GsConfigs.getAllConfigs()
                    .map((e) => e.toGridItem(context))
                    .toList(),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _onPruneImages(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final bgColor = Theme.of(context).scaffoldBackgroundColor;

    final prunable = <File>[];
    final configs = GsConfigs.getAllConfigs();
    for (final config in configs) {
      final items = config.collection.items;
      if (items.isEmpty) continue;

      final valid = config.getAllImages();
      if (valid.isEmpty) continue;

      final folder = valid.first.parent;
      if (!await folder.exists()) continue;

      final list = await folder.list().toList();
      final images = list.whereType<File>();

      final toPrune = images.where((e) => !valid.any((r) => r.name == e.name));
      prunable.addAll(toPrune);
    }

    final pruned = prunable.length;
    for (final file in prunable) {
      try {
        await file.delete();
      } catch (_) {
        continue;
      }
    }

    messenger.showSnackBar(
      SnackBar(
        content: TextParserWidget(
          'Images Removed: (<color=pyro>$pruned</color>)',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: bgColor,
      ),
    );
  }
}

Future<void> _onImportAchievements(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final bgColor = Theme.of(context).scaffoldBackgroundColor;
  try {
    final c = await ExternalImporter.i.importAchievements();
    if (c == null) return;

    String changesToText(int rmv, int mdf, int add) {
      return '<color=pyro>$rmv</color> | '
          '<color=geo>$mdf</color> | '
          '<color=dendro>$add</color>';
    }

    messenger.showSnackBar(
      SnackBar(
        content: TextParserWidget(
          'Groups: (${changesToText(c.grpRmv, c.grpMdf, c.grpAdd)})\n'
          'Achievements: (${changesToText(c.achRmv, c.achMdf, c.achAdd)})',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: bgColor,
      ),
    );
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(
        content: const Text(
          'Could not import!',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: bgColor,
      ),
    );
  }
}
