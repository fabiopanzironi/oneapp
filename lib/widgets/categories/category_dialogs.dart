import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../services/assets/asset_image_catalog.dart';
import '../../services/categories/category_service.dart';
import '../../services/categories/category_order.dart';
import '../common/oneapp_top_header.dart';

part 'category_icon_picker.dart';
part 'category_editor.dart';
part 'category_management.dart';
part 'category_detail.dart';

abstract class _CategoryDialogsBase {
  final CategoryService service;
  const _CategoryDialogsBase(this.service);

  Widget buildCategoryIconPreview(String? iconPath, {double size = 36});

  Future<String?> _pickAssetIcon(BuildContext context, String? currentPath);

  Future<String?> _pickGalleryIcon();

  Future<void> showAddCategoryDialog(
    BuildContext context, {
    ValueChanged<String>? onCreated,
  });

  Future<void> showEditCategoryDialog(
    BuildContext context, {
    required String existingName,
    ValueChanged<String>? onUpdated,
  });

  Future<void> _showCategoryEditorDialog(
    BuildContext context, {
    String? existingName,
    String? existingIcon,
    ValueChanged<String>? onSaved,
  });

  Future<void> showManageCategoriesDialog(
    BuildContext context, {
    VoidCallback? onChanged,
    bool asPage = false,
  });

  Future<void> showCategoryDetailDialog(
    BuildContext context, {
    required String categoryName,
    required int associatedCount,
    VoidCallback? onChanged,
  });
}

class CategoryDialogs extends _CategoryDialogsBase
    with
        _CategoryIconPicker,
        _CategoryEditor,
        _CategoryManagement,
        _CategoryDetail {
  CategoryDialogs(super.service);
}
