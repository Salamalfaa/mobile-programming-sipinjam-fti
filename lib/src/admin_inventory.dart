part of '../main.dart';

const _inventoryCategorySuggestions = [
  'Elektronik',
  'Komputer',
  'Laboratorium',
  'Audio Visual',
  'Peralatan',
  'Kabel & Aksesori',
  'Furniture',
  'Lainnya',
];

class _AdminInventoryPage extends StatefulWidget {
  const _AdminInventoryPage({
    required this.items,
    required this.error,
    required this.backend,
    required this.onSaveItem,
    required this.onDeleteItem,
    required this.onShowQr,
  });

  final List<InventoryRecord> items;
  final String? error;
  final AccountBackend backend;
  final Future<void> Function(InventoryRecord) onSaveItem;
  final Future<void> Function(InventoryRecord) onDeleteItem;
  final Future<void> Function(InventoryRecord) onShowQr;

  @override
  State<_AdminInventoryPage> createState() => _AdminInventoryPageState();
}

class _AdminInventoryPageState extends State<_AdminInventoryPage> {
  final _searchController = TextEditingController();
  String _query = '';
  String _category = 'Semua kategori';
  String _condition = 'Semua kondisi';

  @override
  void didUpdateWidget(covariant _AdminInventoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_category != 'Semua kategori' &&
        !widget.items.any((item) => item.category == _category)) {
      _category = 'Semua kategori';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<InventoryRecord> get _filteredItems {
    final normalizedQuery = _query.trim().toLowerCase();
    return widget.items.where((item) {
      final matchesQuery =
          normalizedQuery.isEmpty ||
          item.name.toLowerCase().contains(normalizedQuery) ||
          item.code.toLowerCase().contains(normalizedQuery) ||
          item.category.toLowerCase().contains(normalizedQuery);
      final matchesCategory =
          _category == 'Semua kategori' || item.category == _category;
      final matchesCondition =
          _condition == 'Semua kondisi' || item.conditionStatus == _condition;
      return matchesQuery && matchesCategory && matchesCondition;
    }).toList();
  }

  Future<void> _confirmDeactivation(
    BuildContext context,
    InventoryRecord item,
  ) async {
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierLabel: 'Konfirmasi nonaktifkan barang',
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: .55),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        final colors = Theme.of(dialogContext).colorScheme;
        return SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Material(
                color: Colors.transparent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: colors.outlineVariant.withValues(alpha: .7),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .24),
                          blurRadius: 30,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: colors.errorContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            color: colors.error,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Nonaktifkan barang?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '"${item.name}" tidak akan tampil lagi sebagai '
                          'inventaris aktif. Anda yakin ingin melanjutkan?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: const ValueKey('inventory-delete-cancel'),
                                onPressed: () =>
                                    Navigator.pop(dialogContext, false),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text('Tidak, batal'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.icon(
                                key: const ValueKey('inventory-delete-confirm'),
                                onPressed: () =>
                                    Navigator.pop(dialogContext, true),
                                icon: const Icon(Icons.delete_outline_rounded),
                                label: const Text('Ya, nonaktifkan'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.error,
                                  foregroundColor: colors.onError,
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: .9, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
    if (confirmed == true) await widget.onDeleteItem(item);
  }

  Future<void> _showItemDialog(
    BuildContext context, {
    InventoryRecord? item,
  }) async {
    final emojiCtrl = TextEditingController(text: item?.emoji ?? '📦');
    final nameCtrl = TextEditingController(text: item?.name ?? '');
    final codeCtrl = TextEditingController(text: item?.code ?? '');
    final categoryCtrl = TextEditingController(text: item?.category ?? '');
    final totalCtrl = TextEditingController(text: '${item?.total ?? 1}');
    final durationCtrl = TextEditingController(
      text: '${item?.durationMinutes ?? 60}',
    );
    final noteCtrl = TextEditingController(text: item?.returnNote ?? '');
    final imageUrlCtrl = TextEditingController(text: item?.imageUrl ?? '');
    Uint8List? imageBytes;
    String imageContentType = 'image/jpeg';
    var saving = false;
    var pickingImage = false;
    var removeImage = false;
    var conditionStatus = item?.conditionStatus ?? 'baik';

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) {
          final screenSize = MediaQuery.sizeOf(ctx);
          final compact = screenSize.width < 600;
          final colors = Theme.of(ctx).colorScheme;
          return StatefulBuilder(
            builder: (ctx, setDialogState) {
              Future<void> pickImage() async {
                setDialogState(() => pickingImage = true);
                try {
                  final selected = await ImagePicker().pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 86,
                    maxWidth: 1800,
                  );
                  if (selected == null) return;
                  if (!ctx.mounted) return;
                  final contentType =
                      selected.mimeType ??
                      switch (selected.name.toLowerCase().split('.').last) {
                        'png' => 'image/png',
                        'webp' => 'image/webp',
                        _ => 'image/jpeg',
                      };
                  if (!const {
                    'image/jpeg',
                    'image/png',
                    'image/webp',
                  }.contains(contentType)) {
                    _showSnackBar(
                      ctx,
                      'Gunakan gambar berformat JPG, PNG, atau WebP.',
                    );
                    return;
                  }
                  final bytes = await selected.readAsBytes();
                  if (!ctx.mounted) return;
                  if (bytes.length >= 5 * 1024 * 1024) {
                    _showSnackBar(ctx, 'Ukuran gambar harus kurang dari 5 MB.');
                    return;
                  }
                  setDialogState(() {
                    imageBytes = bytes;
                    imageContentType = contentType;
                    removeImage = false;
                    imageUrlCtrl.clear();
                  });
                } catch (error) {
                  if (ctx.mounted) {
                    _showSnackBar(
                      ctx,
                      'Gambar gagal dipilih: ${_authError(error)}',
                    );
                  }
                } finally {
                  if (ctx.mounted) {
                    setDialogState(() => pickingImage = false);
                  }
                }
              }

              Future<void> saveItem() async {
                final total = int.tryParse(totalCtrl.text.trim());
                final duration = int.tryParse(durationCtrl.text.trim());
                final imageUrl = imageUrlCtrl.text.trim();
                final validImageUrl = _isValidInventoryImageUrl(imageUrl);
                if (nameCtrl.text.trim().isEmpty ||
                    codeCtrl.text.trim().isEmpty ||
                    total == null ||
                    total < 1 ||
                    duration == null ||
                    duration < 5 ||
                    duration > 1440) {
                  _showSnackBar(
                    ctx,
                    'Isi nama, kode, jumlah minimal 1, dan durasi 5–1440 menit.',
                  );
                  return;
                }
                if (imageBytes == null &&
                    imageUrl.isNotEmpty &&
                    (!validImageUrl || imageUrl.length > 2048)) {
                  _showSnackBar(
                    ctx,
                    'Gunakan URL HTTPS langsung ke gambar (maksimal 2048 karakter), '
                    'bukan tautan halaman berbagi.',
                  );
                  return;
                }

                setDialogState(() => saving = true);
                String? uploadedUrl;
                try {
                  var finalImageUrl = removeImage ? '' : imageUrl;
                  if (imageBytes != null) {
                    uploadedUrl = await widget.backend.uploadInventoryImage(
                      imageBytes!,
                      contentType: imageContentType,
                    );
                    finalImageUrl = uploadedUrl;
                  }
                  await widget.onSaveItem(
                    InventoryRecord(
                      id: item?.id ?? '',
                      emoji: emojiCtrl.text.trim().isEmpty
                          ? '📦'
                          : emojiCtrl.text.trim(),
                      name: nameCtrl.text.trim(),
                      code: codeCtrl.text.trim(),
                      category: categoryCtrl.text.trim().isEmpty
                          ? 'Umum'
                          : categoryCtrl.text.trim(),
                      conditionStatus: conditionStatus,
                      total: total,
                      available: item?.available ?? total,
                      durationMinutes: duration,
                      returnNote: noteCtrl.text.trim(),
                      active: true,
                      imageUrl: finalImageUrl,
                    ),
                  );
                  if (item?.imageUrl.isNotEmpty == true &&
                      item!.imageUrl != finalImageUrl) {
                    try {
                      await widget.backend.deleteInventoryImage(item.imageUrl);
                    } catch (error) {
                      if (ctx.mounted) {
                        _showSnackBar(
                          ctx,
                          'Barang tersimpan, tetapi gambar lama gagal dihapus: '
                          '${_authError(error)}',
                        );
                      }
                    }
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (error) {
                  if (uploadedUrl != null) {
                    try {
                      await widget.backend.deleteInventoryImage(uploadedUrl);
                    } catch (cleanupError) {
                      if (ctx.mounted) {
                        _showSnackBar(
                          ctx,
                          'Gagal menyimpan barang: ${_authError(error)}. '
                          'Gambar yang terunggah juga gagal dibersihkan: '
                          '${_authError(cleanupError)}',
                        );
                      }
                      return;
                    }
                  }
                  if (ctx.mounted) {
                    setDialogState(() => saving = false);
                    _showSnackBar(
                      ctx,
                      'Gagal menyimpan barang: ${_authError(error)}',
                    );
                  }
                }
              }

              Widget labeledField({
                required String label,
                required Widget field,
                String? helper,
              }) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 6),
                        child: Text(
                          label,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      field,
                      if (helper != null) ...[
                        const SizedBox(height: 5),
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            helper,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }

              final imagePreview = imageBytes != null
                  ? Image.memory(imageBytes!, fit: BoxFit.contain)
                  : _isValidInventoryImageUrl(imageUrlCtrl.text.trim())
                  ? Image.network(
                      imageUrlCtrl.text.trim(),
                      fit: BoxFit.contain,
                      cacheWidth: 768,
                      cacheHeight: 768,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.broken_image_outlined,
                        size: 36,
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  : Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 36,
                      color: colors.onSurfaceVariant,
                    );

              return Dialog(
                insetPadding: EdgeInsets.symmetric(
                  horizontal: compact ? 14 : 32,
                  vertical: 20,
                ),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 760,
                    maxHeight: math.max(260, screenSize.height - 40),
                  ),
                  child: Material(
                    color: colors.surface,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            compact ? 18 : 26,
                            18,
                            14,
                            14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(
                                  Icons.inventory_2_outlined,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item == null
                                          ? 'Tambah barang'
                                          : 'Edit barang',
                                      style: Theme.of(ctx).textTheme.titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Atur identitas, jumlah, durasi, dan foto inventaris.',
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Tutup',
                                onPressed: saving
                                    ? null
                                    : () => Navigator.pop(ctx),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 1, color: Theme.of(ctx).dividerColor),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.all(compact ? 18 : 26),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final narrow = constraints.maxWidth < 560;
                                    final imageSection = Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: colors.surfaceContainerLow,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: Theme.of(ctx).dividerColor,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            'Foto barang',
                                            style: TextStyle(
                                              color: colors.onSurface,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Pilih berkas JPG, PNG, WebP atau tempel tautan HTTPS.',
                                            style: TextStyle(
                                              color: colors.onSurfaceVariant,
                                              fontSize: 11,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Container(
                                            height: 150,
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [
                                                  colors
                                                      .surfaceContainerHighest,
                                                  colors.primaryContainer
                                                      .withValues(alpha: .3),
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(13),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: Center(
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  8,
                                                ),
                                                child: imagePreview,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              OutlinedButton.icon(
                                                onPressed:
                                                    saving || pickingImage
                                                    ? null
                                                    : pickImage,
                                                icon: pickingImage
                                                    ? const SizedBox(
                                                        width: 16,
                                                        height: 16,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                            ),
                                                      )
                                                    : const Icon(
                                                        Icons
                                                            .upload_file_rounded,
                                                      ),
                                                label: Text(
                                                  pickingImage
                                                      ? 'Memuat...'
                                                      : 'Pilih berkas',
                                                ),
                                              ),
                                              if (imageBytes != null ||
                                                  imageUrlCtrl.text.isNotEmpty)
                                                TextButton.icon(
                                                  onPressed: saving
                                                      ? null
                                                      : () {
                                                          setDialogState(() {
                                                            imageBytes = null;
                                                            imageUrlCtrl
                                                                .clear();
                                                            removeImage = true;
                                                          });
                                                        },
                                                  icon: const Icon(
                                                    Icons.delete_outline,
                                                  ),
                                                  label: const Text(
                                                    'Hapus foto',
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                    final imageUrlField = labeledField(
                                      label: 'Tautan gambar',
                                      helper: 'Opsional. Gunakan tautan HTTPS langsung ke berkas gambar; halaman berbagi tidak didukung.',
                                      field: TextField(
                                        key: const ValueKey(
                                          'inventory-image-url',
                                        ),
                                        controller: imageUrlCtrl,
                                        enabled: !saving && imageBytes == null,
                                        keyboardType: TextInputType.url,
                                        onChanged: (value) => setDialogState(
                                          () => removeImage = value
                                              .trim()
                                              .isEmpty,
                                        ),
                                        decoration: const InputDecoration(
                                          hintText:
                                              'https://contoh.com/gambar.jpg',
                                          prefixIcon: Icon(Icons.link_rounded),
                                        ),
                                      ),
                                    );
                                    if (narrow) {
                                      return Column(
                                        children: [
                                          imageSection,
                                          const SizedBox(height: 14),
                                          imageUrlField,
                                        ],
                                      );
                                    }
                                    return Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: imageSection),
                                        const SizedBox(width: 16),
                                        Expanded(child: imageUrlField),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 4),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final columns = constraints.maxWidth >= 560
                                        ? 2
                                        : 1;
                                    final fields = <Widget>[
                                      labeledField(
                                        label: 'Ikon (emoji)',
                                        field: TextField(
                                          controller: emojiCtrl,
                                          enabled: !saving,
                                          decoration: const InputDecoration(
                                            hintText: '📦',
                                            prefixIcon: Icon(
                                              Icons.emoji_emotions_outlined,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Nama barang',
                                        field: TextField(
                                          key: const ValueKey('inventory-name'),
                                          controller: nameCtrl,
                                          enabled: !saving,
                                          decoration: const InputDecoration(
                                            hintText: 'Contoh: Proyektor',
                                            prefixIcon: Icon(
                                              Icons.inventory_2_outlined,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Kode barang',
                                        field: TextField(
                                          controller: codeCtrl,
                                          enabled: !saving,
                                          decoration: const InputDecoration(
                                            hintText: 'Contoh: BRG-008',
                                            prefixIcon: Icon(
                                              Icons.qr_code_2_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Kategori',
                                        helper: 'Pilih kategori yang disarankan atau ketik kategori baru.',
                                        field: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            TextField(
                                              controller: categoryCtrl,
                                              enabled: !saving,
                                              decoration: const InputDecoration(
                                                hintText: 'Contoh: Elektronik',
                                                prefixIcon: Icon(
                                                  Icons.category_outlined,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              children: [
                                                for (final suggestion
                                                    in _inventoryCategorySuggestions)
                                                  ActionChip(
                                                    label: Text(suggestion),
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    onPressed: saving
                                                        ? null
                                                        : () => setDialogState(
                                                            () =>
                                                                categoryCtrl
                                                                        .text =
                                                                    suggestion,
                                                          ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Kondisi barang',
                                        helper: 'Status kondisi juga terlihat pada daftar inventaris mahasiswa.',
                                        field: DropdownButtonFormField<String>(
                                          key: const ValueKey(
                                            'inventory-condition',
                                          ),
                                          initialValue: conditionStatus,
                                          decoration: const InputDecoration(
                                            prefixIcon: Icon(
                                              Icons.health_and_safety_outlined,
                                            ),
                                          ),
                                          items: [
                                            for (final status
                                                in inventoryConditionStatuses)
                                              DropdownMenuItem(
                                                value: status,
                                                child: Text(
                                                  inventoryConditionLabel(
                                                    status,
                                                  ),
                                                ),
                                              ),
                                          ],
                                          onChanged: saving
                                              ? null
                                              : (value) {
                                                  if (value != null) {
                                                    setDialogState(
                                                      () => conditionStatus =
                                                          value,
                                                    );
                                                  }
                                                },
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Jumlah total barang',
                                        field: TextField(
                                          controller: totalCtrl,
                                          enabled: !saving,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            hintText: 'Minimal 1',
                                            prefixIcon: Icon(
                                              Icons.numbers_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Durasi pinjam (menit)',
                                        helper: 'Rentang 5–1440 menit.',
                                        field: TextField(
                                          controller: durationCtrl,
                                          enabled: !saving,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            hintText: '60',
                                            prefixIcon: Icon(
                                              Icons.schedule_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                      labeledField(
                                        label: 'Catatan pengembalian',
                                        field: TextField(
                                          controller: noteCtrl,
                                          enabled: !saving,
                                          maxLines: 3,
                                          decoration: const InputDecoration(
                                            hintText: 'Instruksi atau kondisi saat dikembalikan',
                                            alignLabelWithHint: true,
                                            prefixIcon: Icon(
                                              Icons.notes_rounded,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ];
                                    if (columns == 1) {
                                      return Column(children: fields);
                                    }
                                    return Wrap(
                                      spacing: 16,
                                      runSpacing: 0,
                                      children: [
                                        for (
                                          var index = 0;
                                          index < fields.length;
                                          index++
                                        )
                                          SizedBox(
                                            width:
                                                (constraints.maxWidth - 16) / 2,
                                            child: fields[index],
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        Divider(height: 1, color: Theme.of(ctx).dividerColor),
                        Padding(
                          padding: EdgeInsets.all(compact ? 16 : 22),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final cancel = OutlinedButton(
                                onPressed: saving
                                    ? null
                                    : () => Navigator.pop(ctx),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text('Batal'),
                              );
                              final save = FilledButton.icon(
                                onPressed: saving ? null : saveItem,
                                icon: saving
                                    ? const SizedBox(
                                        width: 17,
                                        height: 17,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.save_outlined),
                                label: Text(
                                  saving ? 'Menyimpan...' : 'Simpan barang',
                                ),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              );
                              return Row(
                                children: [
                                  Expanded(child: cancel),
                                  const SizedBox(width: 12),
                                  Expanded(child: save),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      // Keep controllers alive until the dialog's reverse transition finishes.
      await Future<void>.delayed(const Duration(milliseconds: 220));
      emojiCtrl.dispose();
      nameCtrl.dispose();
      codeCtrl.dispose();
      categoryCtrl.dispose();
      totalCtrl.dispose();
      durationCtrl.dispose();
      noteCtrl.dispose();
      imageUrlCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = _filteredItems;
    final categories =
        widget.items.map((item) => item.category).toSet().toList()..sort();
    final totalUnits = widget.items.fold<int>(
      0,
      (total, item) => total + item.total,
    );
    final availableUnits = widget.items.fold<int>(
      0,
      (total, item) => total + item.available,
    );
    final summaries = [
      _InventorySummary(
        label: 'Jenis barang',
        value: '${widget.items.length}',
        icon: Icons.category_outlined,
      ),
      _InventorySummary(
        label: 'Jumlah unit',
        value: '$totalUnits',
        icon: Icons.inventory_2_outlined,
      ),
      _InventorySummary(
        label: 'Unit tersedia',
        value: '$availableUnits',
        icon: Icons.check_circle_outline_rounded,
      ),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _PageTitle(
          title: 'Kelola Inventaris FTI',
          subtitle:
              'Kelola kategori, kondisi, foto, stok, dan informasi peminjaman.',
          compactTrailingOnTop: true,
          trailing: MediaQuery.sizeOf(context).width < 560
              ? IconButton.filled(
                  tooltip: 'Tambah Barang',
                  onPressed: () => _showItemDialog(context),
                  icon: const Icon(Icons.add_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: _bluePrimary,
                    foregroundColor: Colors.white,
                    fixedSize: const Size(42, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                )
              : ElevatedButton.icon(
                  onPressed: () => _showItemDialog(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah Barang'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _bluePrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
        ),
        if (widget.error != null)
          _StatusStrip(title: 'Inventaris gagal dimuat', detail: widget.error!),
        const SizedBox(height: 10),
        if (widget.items.isNotEmpty) ...[
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 560) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var index = 0; index < summaries.length; index++) ...[
                      Expanded(
                        child: _InventorySummary(
                          label: summaries[index].label,
                          value: summaries[index].value,
                          icon: summaries[index].icon,
                          compact: true,
                        ),
                      ),
                      if (index < summaries.length - 1)
                        const SizedBox(width: 8),
                    ],
                  ],
                );
              }
              return Wrap(spacing: 10, runSpacing: 10, children: summaries);
            },
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('admin-inventory-search'),
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hint: _query.isEmpty
                  ? _MarqueeText(
                      text: 'Cari nama, kode, atau kategori...',
                      alwaysScroll: MediaQuery.sizeOf(context).width < 600,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant
                            .withValues(alpha: .72),
                        fontSize: 15,
                      ),
                    )
                  : null,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian inventaris',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 560;
              final colors = Theme.of(context).colorScheme;
              final filterTextStyle = TextStyle(
                fontSize: compact ? 12 : 14,
                color: colors.onSurface,
              );
              final filterWidth = compact
                  ? (constraints.maxWidth - 8) / 2
                  : 220.0;
              return Wrap(
                spacing: compact ? 8 : 10,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: filterWidth,
                    child: DropdownButtonFormField<String>(
                      key: const ValueKey('admin-inventory-category-filter'),
                      isExpanded: true,
                      iconSize: compact ? 18 : 24,
                      iconEnabledColor: colors.onSurfaceVariant,
                      dropdownColor: colors.surface,
                      initialValue: _category,
                      style: filterTextStyle,
                      decoration: InputDecoration(
                        labelText: 'Kategori',
                        labelStyle: TextStyle(
                          fontSize: compact ? 11 : 14,
                          color: colors.onSurfaceVariant,
                        ),
                        prefixIcon: Icon(
                          Icons.category_outlined,
                          size: compact ? 18 : 24,
                          color: colors.onSurfaceVariant,
                        ),
                        prefixIconConstraints: compact
                            ? const BoxConstraints(minWidth: 32, minHeight: 40)
                            : null,
                        isDense: compact,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: compact ? 8 : 12,
                          vertical: compact ? 8 : 10,
                        ),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: 'Semua kategori',
                          child: Text(
                            'Semua kategori',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        for (final category in categories)
                          DropdownMenuItem(
                            value: category,
                            child: Text(
                              category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => _category = value ?? 'Semua kategori'),
                    ),
                  ),
                  SizedBox(
                    width: filterWidth,
                    child: DropdownButtonFormField<String>(
                      key: const ValueKey('admin-inventory-condition-filter'),
                      isExpanded: true,
                      iconSize: compact ? 18 : 24,
                      iconEnabledColor: colors.onSurfaceVariant,
                      dropdownColor: colors.surface,
                      initialValue: _condition,
                      style: filterTextStyle,
                      decoration: InputDecoration(
                        labelText: 'Kondisi',
                        labelStyle: TextStyle(
                          fontSize: compact ? 11 : 14,
                          color: colors.onSurfaceVariant,
                        ),
                        prefixIcon: Icon(
                          Icons.health_and_safety_outlined,
                          size: compact ? 18 : 24,
                          color: colors.onSurfaceVariant,
                        ),
                        prefixIconConstraints: compact
                            ? const BoxConstraints(minWidth: 32, minHeight: 40)
                            : null,
                        isDense: compact,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: compact ? 8 : 12,
                          vertical: compact ? 8 : 10,
                        ),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: 'Semua kondisi',
                          child: Text(
                            'Semua kondisi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        for (final status in inventoryConditionStatuses)
                          DropdownMenuItem(
                            value: status,
                            child: Text(inventoryConditionLabel(status)),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => _condition = value ?? 'Semua kondisi'),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
        ],
        if (widget.items.isEmpty && widget.error == null)
          const _StatusStrip(
            title: 'Inventaris masih kosong',
            detail: 'Tambahkan inventaris untuk mulai menerima peminjaman.',
          ),
        if (widget.items.isNotEmpty && visibleItems.isEmpty)
          const _StatusStrip(
            title: 'Tidak ada barang yang cocok',
            detail: 'Coba ubah kata pencarian, kategori, atau kondisi.',
          ),
        if (visibleItems.isNotEmpty)
          _inventoryGrid(
            context,
            visibleItems,
            (item) => _InventoryTile(
              emoji: item.emoji,
              imageUrl: item.imageUrl,
              name: item.name,
              code: item.code,
              availability: '${item.available} dari ${item.total} tersedia',
              category: item.category,
              conditionStatus: item.conditionStatus,
              durationMinutes: item.durationMinutes,
              available: item.available,
              total: item.total,
              onEdit: () => _showItemDialog(context, item: item),
              onDelete: () => _confirmDeactivation(context, item),
              onQr: () => widget.onShowQr(item),
            ),
          ),
      ],
    );
  }
}

class _InventorySummary extends StatelessWidget {
  const _InventorySummary({
    required this.label,
    required this.value,
    required this.icon,
    this.compact = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      key: ValueKey('admin-inventory-summary-$label'),
      constraints: BoxConstraints(minHeight: compact ? 76 : 0),
      padding: EdgeInsets.all(compact ? 10 : 11),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .6)),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 17, color: colors.primary),
                    const SizedBox(width: 6),
                    Text(
                      value,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: colors.primary),
                const SizedBox(width: 8),
                Text(
                  '$value $label',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
    );
  }
}

// ==========================================
// JELAJAHI BARANG (STUDENT EXPLORE)
// ==========================================
