import 'package:flutter/material.dart';

/// 城市 / 县名输入 + 本地行政区列表联想。
class CityNameAutocompleteField extends StatelessWidget {
  const CityNameAutocompleteField({
    super.key,
    required this.controller,
    required this.cityNames,
    this.onSelected,
    this.validator,
  });

  final TextEditingController controller;
  final List<String> cityNames;
  final ValueChanged<String>? onSelected;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      optionsBuilder: (TextEditingValue value) {
        final String query = value.text.trim();
        if (query.isEmpty) {
          return const Iterable<String>.empty();
        }
        final String q = query.toLowerCase();
        return cityNames.where((String name) {
          final String n = name.toLowerCase();
          return n.contains(q) || n.startsWith(q);
        }).take(12);
      },
      onSelected: (String selection) {
        controller.text = selection;
        onSelected?.call(selection);
      },
      fieldViewBuilder: (
        BuildContext context,
        TextEditingController fieldController,
        FocusNode focusNode,
        VoidCallback onFieldSubmitted,
      ) {
        if (controller.text.isNotEmpty && fieldController.text.isEmpty) {
          fieldController.text = controller.text;
        }
        return TextFormField(
          controller: fieldController,
          focusNode: focusNode,
          decoration: const InputDecoration(
            labelText: '城市 / 县名',
            hintText: '输入或选择，如：杭州、婺源',
            helperText: '支持地级市与县（旗）；数据来自本地行政区',
            helperMaxLines: 2,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            suffixIcon: Icon(Icons.search_rounded),
          ),
          validator: validator,
          onChanged: (String value) {
            controller.text = value;
          },
          onFieldSubmitted: (_) {
            controller.text = fieldController.text;
            onFieldSubmitted();
          },
        );
      },
      optionsViewBuilder: (
        BuildContext context,
        AutocompleteOnSelected<String> onSelected,
        Iterable<String> options,
      ) {
        final List<String> list = options.toList();
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220, minWidth: 280),
              child: ListView.separated(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (BuildContext context, int index) {
                  final String name = list[index];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.location_city_outlined, size: 20),
                    title: Text(name),
                    onTap: () => onSelected(name),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
