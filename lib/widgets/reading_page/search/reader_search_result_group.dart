import 'package:anx_reader/models/search_result_model.dart';
import 'package:anx_reader/widgets/common/container/filled_container.dart';
import 'package:flutter/material.dart';

String readerSearchGroupKey(SearchResultModel result) {
  if (result.subitems.isNotEmpty) return result.subitems.first.cfi;
  return '${result.label}|${result.cfi}';
}

class ReaderSearchResultGroup extends StatelessWidget {
  const ReaderSearchResultGroup({
    super.key,
    required this.result,
    required this.expanded,
    required this.onToggle,
    required this.onSelect,
  });

  final SearchResultModel result;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<SearchResultSubitemModel> onSelect;

  @override
  Widget build(BuildContext context) {
    final matchStyle = TextStyle(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.bold,
    );
    const prePostStyle = TextStyle(color: Colors.grey);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          onPressed: onToggle,
          child: Row(
            children: [
              Flexible(child: Text(result.label)),
              Icon(expanded ? Icons.expand_less : Icons.expand_more),
              Text(
                result.subitems.length.toString(),
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
        if (expanded)
          for (final subItem in result.subitems)
            FilledContainer(
              margin: const EdgeInsets.only(bottom: 5),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              radius: 10,
              child: InkWell(
                onTap: () => onSelect(subItem),
                child: RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(text: subItem.pre, style: prePostStyle),
                      TextSpan(text: subItem.match, style: matchStyle),
                      TextSpan(text: subItem.post, style: prePostStyle),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
