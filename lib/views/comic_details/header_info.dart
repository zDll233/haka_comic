import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/utils/common.dart';
import 'package:haka_comic/utils/extension.dart';
import 'package:haka_comic/views/comic_details/icon_text.dart';
import 'package:haka_comic/widgets/toast.dart';
import 'package:haka_comic/widgets/ui_image.dart';

class ComicHeaderInfo extends StatelessWidget {
  const ComicHeaderInfo({super.key, required this.data});

  final Comic data;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        UiImage(
          borderRadius: BorderRadius.circular(12.0),
          shape: BoxShape.rectangle,
          url: data.thumb.url,
          cacheKey: data.thumb.cacheKey,
          height: 170,
          width: 115,
          cacheWidth: 115,
          filterQuality: FilterQuality.medium,
        ),
        Expanded(
          child: Column(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectionArea(
                child: Text(
                  data.title,
                  style: context.textTheme.titleMedium,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (data.author?.isNotEmpty == true)
                _InfoRow(
                  onTap: () => context.push(
                    Uri(
                      path: '/search_comics',
                      queryParameters: {'keyword': data.author!},
                    ).toString(),
                  ),
                  data: data.author,
                  icon: Icons.person,
                ),
              if (data.chineseTeam.isNotEmpty == true)
                _InfoRow(
                  onTap: () => context.push(
                    Uri(
                      path: '/search_comics',
                      queryParameters: {'keyword': data.chineseTeam},
                    ).toString(),
                  ),
                  data: data.chineseTeam,
                  icon: Icons.translate,
                ),
              Row(
                spacing: 10,
                children: [
                  IconText(
                    icon: const Icon(
                      Icons.favorite,
                      size: 16,
                      color: Colors.redAccent,
                    ),
                    text: formatNumber(data.totalLikes),
                  ),
                  IconText(
                    icon: const Icon(
                      Icons.visibility,
                      size: 16,
                      color: Colors.amber,
                    ),
                    text: formatNumber(data.totalViews),
                  ),
                  IconText(
                    icon: const Icon(
                      Icons.image,
                      size: 16,
                      color: Colors.green,
                    ),
                    text: formatNumber(data.pagesCount),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.data, this.onTap, required this.icon});

  final String? data;
  final VoidCallback? onTap;
  final IconData icon;

  Future<void> _copyData() async {
    await Clipboard.setData(ClipboardData(text: data ?? ''));
    Toast.show(message: '已复制');
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onLongPress: _copyData,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: Icon(
                    icon,
                    size: 15,
                    color: context.colorScheme.primary,
                  ),
                ),
                Flexible(
                  child: Text(
                    data ?? '',
                    style: TextStyle(
                      color: context.colorScheme.primary,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _copyData,
          child: Icon(
            Icons.copy_rounded,
            size: 14,
            color: context.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}
