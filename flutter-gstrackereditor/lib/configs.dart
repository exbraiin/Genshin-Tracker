import 'dart:io';

import 'package:dartx/dartx.dart';
import 'package:data_editor/db/database.dart';
import 'package:data_editor/db/external/external_importer.dart';
import 'package:data_editor/db/external/gs_ambr/gs_import_dialog.dart';
import 'package:data_editor/db/external/gs_ambr/src/import_api.dart';
import 'package:data_editor/db/ge_enums.dart';
import 'package:data_editor/db/model_ext.dart';
import 'package:data_editor/db_ext/data_validator.dart' as vd;
import 'package:data_editor/db_ext/datafield.dart';
import 'package:data_editor/db_ext/datafields_util.dart';
import 'package:data_editor/db_ext/src/abstract/gs_model_ext.dart';
import 'package:data_editor/screens/item_edit_screen.dart';
import 'package:data_editor/screens/items_list_screen.dart';
import 'package:data_editor/style/assets.dart';
import 'package:data_editor/style/style.dart';
import 'package:data_editor/style/utils.dart';
import 'package:data_editor/widgets/gs_grid_item.dart';
import 'package:data_editor/widgets/gs_selector/gs_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gsdatabase/gsdatabase.dart';

final _fandomIcon = Image.asset(Assets.fandomFavicon);

class GsConfigs<T extends GsModel<T>> {
  final String title;
  final GsModelExt<T> pageBuilder;
  final Iterable<File> Function(T item) _images;
  final GsItemDecor Function(T item) itemDecoration;
  final List<GsFieldFilter<T>> filters;
  final Iterable<DataButton<T>> import;
  final Iterable<T> Function(Iterable<T> c)? sort;

  Items<T> get collection {
    try {
      return Database.i.of<T>();
    } catch (error) {
      if (kDebugMode) print('\x1b[31mNo such collection: $T');
      rethrow;
    }
  }

  GsConfigs._({
    required this.title,
    required this.pageBuilder,
    required this.itemDecoration,
    required this._images,
    this.sort,
    this.import = const [],
    this.filters = const [],
  });

  static final _map = <Type, GsConfigs>{
    GsAchievementGroup: GsConfigs<GsAchievementGroup>._(
      title: 'Achievement Category',
      pageBuilder: const vd.GsAchievementGroupExt(),
      images: (e) => [e.image].whereNotNull(),
      itemDecoration: (item) {
        return GsItemDecor.rarity(
          label: '${item.achievements} (${item.rewards}✦)\n${item.name}',
          version: item.version,
          rarity: 4,
          image: item.image,
          child: GsOrderOrb(item.order.toString()),
        );
      },
      filters: [GsFieldFilter.version((i) => i.version)],
    ),
    GsAchievement: GsConfigs<GsAchievement>._(
      title: 'Achievement',
      pageBuilder: const vd.GsAchievementExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) {
        return GsItemDecor.rarity(
          label: '${item.name}\n(${item.reward}✦)',
          version: item.version,
          rarity: 4,
          image: item.image,
        );
      },
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.fromEnum('Type', GeAchievementType.values, (i) => i.type),
        GsFieldFilter(
          'Category',
          ValidateModels<GsAchievementGroup>().filters,
          (i) => i.group,
        ),
      ],
    ),
    GsArtifact: GsConfigs<GsArtifact>._(
      title: 'Artifacts',
      pageBuilder: const vd.GsArtifactExt(),
      images: (item) => item.pieces.map((e) => e.image).whereNotNull(),
      itemDecoration: (item) => GsItemDecor.rarity(
        label: item.name,
        version: item.version,
        rarity: item.rarity,
        image: item.image,
        regionColor: GsStyle.getRegionElementColor(item.region),
      ),
      import: [
        DataButton(
          'Import from ${ImportApi.i.name}',
          icon: ImportApi.i.icon,
          GsImportDialog.i.fetchArtifact,
        ),
      ],
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.rarity((i) => i.rarity),
        GsFieldFilter.fromEnum('Region', GeRegionType.values, (i) => i.region),
      ],
    ),
    GsBanner: GsConfigs<GsBanner>._(
      title: 'Banners',
      pageBuilder: const vd.GsBannerExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) {
        final data = item.feature5.firstOrNull;
        final image = data != null
            ? (Database.i.of<GsCharacter>().getItem(data)?.image ??
                  Database.i.of<GsWeapon>().getItem(data)?.image)
            : null;

        return GsItemDecor.color(
          label: '${item.dateStart.toString().split(' ').first}\n${item.name}',
          version: item.version,
          color: item.type.color,
          image: image,
          duration:
              item.type == GeBannerType.beginner ||
                  item.type == GeBannerType.standard
              ? null
              : item.dateStart.difference(item.dateEnd).abs(),
        );
      },
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.fromEnum('Type', GeBannerType.values, (i) => i.type),
      ],
    ),
    GsCharacter: GsConfigs<GsCharacter>._(
      title: 'Characters',
      pageBuilder: const vd.GsCharacterExt(),
      images: (item) =>
          [item.image, item.constellationImage, item.fullart].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.rarity(
        label: item.name,
        version: item.version,
        rarity: item.rarity.coerceAtLeast(1),
        image: item.image,
        regionColor: GsStyle.getRegionElementColor(item.region),
      ),
      import: [
        DataButton(
          'Import from ${ImportApi.i.name}',
          icon: ImportApi.i.icon,
          GsImportDialog.i.fetchCharacter,
        ),
        DataButton(
          'Import from fandom URL',
          icon: _fandomIcon,
          (ctx, item) => ExternalImporter.i.importCharacter(item),
        ),
      ],
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.fromEnum('Region', GeRegionType.values, (i) => i.region),
        GsFieldFilter.rarity((i) => i.rarity, 4),
        GsFieldFilter.fromEnum(
          'Element',
          GeElementType.values,
          (i) => i.element,
        ),
        GsFieldFilter.fromEnum('Weapon', GeWeaponType.values, (i) => i.weapon),
        GsFieldFilter.fromEnum(
          'Ascension Stat',
          GeCharacterAscStatType.values,
          (i) => i.ascStatType,
        ),
      ],
    ),
    GsCharacterSkin: GsConfigs<GsCharacterSkin>._(
      title: 'Character Outfits',
      pageBuilder: const vd.GsCharacterSkinExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) {
        final char = Database.i.of<GsCharacter>().getItem(item.character);
        return GsItemDecor.rarity(
          label: item.name,
          version: item.version,
          rarity: item.rarity,
          image: char?.image,
          regionColor: GsStyle.getRegionElementColor(
            char?.region ?? GeRegionType.none,
          ),
        );
      },
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.rarity((i) => i.rarity),
      ],
    ),
    GsMaterial: GsConfigs<GsMaterial>._(
      title: 'Materials',
      pageBuilder: const vd.GsMaterialExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.rarity(
        label: item.name,
        version: item.version,
        rarity: item.rarity,
        image: item.image,
        regionColor: GsStyle.getRegionElementColor(item.region),
        child: item.subgroup != 0 ? GsOrderOrb(item.subgroup.toString()) : null,
      ),
      import: [
        DataButton(
          'Import from ${ImportApi.i.name}',
          icon: ImportApi.i.icon,
          GsImportDialog.i.fetchMaterial,
        ),
      ],
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.rarity((i) => i.rarity),
        GsFieldFilter.fromEnum('Region', GeRegionType.values, (i) => i.region),
        GsFieldFilter.fromEnum('Group', GeMaterialType.values, (i) => i.group),
        GsFieldFilter('Ingredient', [
          const GsSelectItem('true', 'Yes'),
          const GsSelectItem('false', 'No'),
        ], (i) => i.ingredient.toString()),
      ],
    ),
    GsNamecard: GsConfigs<GsNamecard>._(
      title: 'Namecards',
      pageBuilder: const vd.GsNamecardExt(),
      images: (item) => [item.image, item.background].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.color(
        label: item.name,
        version: item.version,
        color: GsStyle.getNamecardColor(item.type),
        image: item.image,
      ),
      import: [
        DataButton(
          'Import from ${ImportApi.i.name}',
          icon: ImportApi.i.icon,
          GsImportDialog.i.fetchNamecard,
        ),
      ],
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.rarity((i) => i.rarity),
        GsFieldFilter.fromEnum('Type', GeNamecardType.values, (i) => i.type),
      ],
    ),
    GsRecipe: GsConfigs<GsRecipe>._(
      title: 'Recipes',
      pageBuilder: const vd.GsRecipeExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.rarity(
        label: item.name,
        version: item.version,
        rarity: item.rarity,
        image: item.image,
      ),
      import: [
        DataButton(
          'Import from ${ImportApi.i.name}',
          icon: ImportApi.i.icon,
          GsImportDialog.i.fetchRecipe,
        ),
      ],
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.rarity((i) => i.rarity),
        GsFieldFilter.fromEnum('Type', GeRecipeType.values, (i) => i.type),
        GsFieldFilter.fromEnum(
          'Effect',
          GeRecipeEffectType.values,
          (i) => i.effect,
        ),
      ],
    ),
    GsFurnitureChest: GsConfigs<GsFurnitureChest>._(
      title: 'Remarkable Chests',
      pageBuilder: const vd.GsFurnitureChestExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.rarity(
        label: item.name,
        version: item.version,
        rarity: item.rarity,
        image: item.image,
        regionColor: GsStyle.getRegionElementColor(item.region),
      ),
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.rarity((i) => i.rarity),
        GsFieldFilter.fromEnum('Region', GeRegionType.values, (i) => i.region),
        GsFieldFilter.fromEnum(
          'Type',
          GeSereniteaSetType.values,
          (i) => i.type,
        ),
      ],
      import: [
        DataButton(
          'Import from ${ImportApi.i.name}',
          icon: ImportApi.i.icon,
          GsImportDialog.i.fetchFurniture,
        ),
      ],
    ),
    GsSereniteaSet: GsConfigs<GsSereniteaSet>._(
      title: 'Sereniteas',
      pageBuilder: const vd.GsSereniteaSetExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.color(
        label: item.name,
        version: item.version,
        color: item.category.color,
      ),
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.fromEnum(
          'Category',
          GeSereniteaSetType.values,
          (i) => i.category,
        ),
      ],
      import: [
        DataButton(
          'Import from ${ImportApi.i.name}',
          icon: ImportApi.i.icon,
          GsImportDialog.i.fetchSereniteaSet,
        ),
        DataButton(
          'Import from fandom URL',
          icon: _fandomIcon,
          (ctx, item) => ExternalImporter.i.importSereniteaSet(item),
        ),
      ],
    ),
    GsSpincrystal: GsConfigs<GsSpincrystal>._(
      title: 'Spincrystals',
      pageBuilder: const vd.GsSpincrystalExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.rarity(
        label: '${item.number}',
        version: item.version,
        rarity: 5,
        regionColor: GsStyle.getRegionElementColor(item.region),
      ),
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.fromEnum('Region', GeRegionType.values, (i) => i.region),
      ],
    ),
    GsEnvisagedEcho: GsConfigs<GsEnvisagedEcho>._(
      title: 'Envisaged Echo',
      pageBuilder: const vd.GsEnvisagedEchoExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.color(
        label: item.name,
        image: item.image,
        version: item.version,
        color: GsStyle.getRarityColor(4),
      ),
    ),
    GsThespianTrick: GsConfigs<GsThespianTrick>._(
      title: 'Thespian Trick',
      pageBuilder: const vd.GsThespianTrickExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) {
        final char = Database.i.of<GsCharacter>().getItem(item.character);
        return GsItemDecor.rarity(
          label: item.name,
          version: item.version,
          rarity: item.rarity,
          image: char?.image,
          child: GsOrderOrb(item.season.toString()),
        );
      },
      import: [
        DataButton(
          'Import from fandom URL',
          icon: _fandomIcon,
          (ctx, item) => ExternalImporter.i.importThespianTrick(item),
        ),
      ],
    ),
    GsEvent: GsConfigs<GsEvent>._(
      title: 'Events',
      pageBuilder: const vd.GsEventExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.color(
        label: item.name,
        version: item.version,
        color: GsStyle.getVersionColor(item.version),
        child: GsOrderOrb(item.type.name.substring(0, 1).capitalize()),
      ),
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.fromEnum('Type', GeEventType.values, (i) => i.type),
      ],
    ),
    GsLunarArcana: GsConfigs<GsLunarArcana>._(
      title: 'Lunar Arcana',
      pageBuilder: const vd.GsLunarArcanaExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.color(
        label: item.name,
        version: item.version,
        color: GsStyle.getVersionColor(item.version),
        child: GsOrderOrb(item.number.toString()),
      ),
      import: [
        DataButton(
          'Import from fandom URL',
          icon: _fandomIcon,
          (ctx, item) => ExternalImporter.i.importLunarArcana(item),
        ),
      ],
    ),
    GsWeapon: GsConfigs<GsWeapon>._(
      title: 'Weapons',
      pageBuilder: const vd.GsWeaponExt(),
      images: (item) => [item.image, item.imageAsc].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.rarity(
        label: item.name,
        version: item.version,
        rarity: item.rarity,
        image: item.image,
      ),
      import: [
        DataButton(
          'Import from ${ImportApi.i.name}',
          icon: ImportApi.i.icon,
          GsImportDialog.i.fetchWeapon,
        ),
      ],
      filters: [
        GsFieldFilter.version((i) => i.version),
        GsFieldFilter.rarity((i) => i.rarity),
        GsFieldFilter.fromEnum('Type', GeWeaponType.values, (i) => i.type),
        GsFieldFilter.fromEnum(
          'Source',
          GeItemSourceType.values,
          (i) => i.source,
        ),
        GsFieldFilter.fromEnum(
          'Stat Type',
          GeWeaponAscStatType.values,
          (i) => i.statType,
        ),
      ],
    ),
    GsBattlepass: GsConfigs<GsBattlepass>._(
      title: 'Battlepass',
      pageBuilder: const vd.GsBattlepassExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.color(
        label: item.name,
        version: item.version,
        color: GsStyle.getVersionColor(item.version),
        image: item.image,
      ),
    ),
    GsVersion: GsConfigs<GsVersion>._(
      title: 'Versions',
      pageBuilder: const vd.GsVersionExt(),
      images: (item) => [item.image].whereNotNull(),
      itemDecoration: (item) => GsItemDecor.color(
        label: item.label,
        version: item.id,
        color: GsStyle.getVersionColor(item.id),
      ),
    ),
  };

  static GsConfigs<T>? of<T extends GsModel<T>>() {
    return _map[T] as GsConfigs<T>?;
  }

  static Iterable<GsConfigs> getAllConfigs() {
    return _map.values;
  }

  Future<void> checkItems(vd.DataValidator validator) {
    return validator.checkItems<T>();
  }

  Iterable<File> getAllImages() {
    return collection.items.expand((e) => _images(e));
  }

  Widget toGridItem(BuildContext context) {
    final level = vd.DataValidator.i.getMaxLevel<T>();
    final version = collection.items
        .map((e) => itemDecoration(e).version)
        .toSet()
        .sortedBy((element) => element)
        .lastOrNull;

    return GsGridItem(
      color: Colors.grey,
      label: title,
      version: version ?? '',
      validLevel: level,
      onTap: () => openListScreen(context),
    );
  }

  void openListScreen(BuildContext context, {String? version}) {
    context.pushWidget(
      ItemsListScreen<T>(
        title: title,
        list: () =>
            sort?.call(collection.items.sorted()).toList() ??
            collection.items.sorted(),
        version: version,
        getDecor: itemDecoration,
        onTap: openEditScreen,
        filters: filters,
      ),
    );
  }

  void openEditScreen(BuildContext context, T? item) {
    context.pushWidget(
      ItemEditScreen<T>(
        item: item,
        title: title,
        collection: collection,
        modelExt: pageBuilder,
        import: import,
      ),
    );
  }
}

class GsOrderOrb extends StatelessWidget {
  final String order;
  const GsOrderOrb(this.order, {super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 4,
      left: 4,
      child: Container(
        height: 24,
        constraints: const BoxConstraints(minWidth: 24),
        alignment: Alignment.center,
        padding: const EdgeInsets.fromLTRB(2, 1, 2, 0),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.black),
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [
              Color.lerp(Colors.black, Colors.white, 0.4)!,
              Color.lerp(Colors.black, Colors.black, 0.4)!,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            order,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}
