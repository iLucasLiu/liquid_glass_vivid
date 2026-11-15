import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';

import 'src/material_compat.dart';

/// 可直接复制的按钮接入：正文是唯一背景源，标题、按钮和分类行都在源外。
class GlassButtonExample extends StatefulWidget {
  const GlassButtonExample({super.key});
  @override
  State<GlassButtonExample> createState() => _GlassButtonExampleState();
}

class _GlassButtonExampleState extends State<GlassButtonExample> {
  static const _categories = ['全部', '照片', '收藏', '最近浏览', '离线内容'];
  var _selected = 0;
  var _favorite = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: LiquidGlassBackdropScope(
        forceTexture: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LiquidGlassBackdrop(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 180, 16, 40),
                itemCount: 30,
                itemBuilder: (_, i) => Container(
                  height: 120,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: Colors.primaries[i % Colors.primaries.length]
                        .withValues(alpha: .2),
                  ),
                  child: Text(
                    '${_categories[_selected]} · 第 ${i + 1} 项\n上下滚动，观察按钮背景的折射',
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(
                      children: [
                        LiquidGlassButton(
                          tooltip: '返回',
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: const Icon(Icons.arrow_back),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text('玻璃按钮示例', style: TextStyle(fontSize: 20)),
                        ),
                        LiquidGlassButton(
                          tooltip: _favorite ? '取消收藏' : '收藏',
                          onPressed: () =>
                              setState(() => _favorite = !_favorite),
                          child: Icon(
                            _favorite ? Icons.favorite : Icons.favorite_border,
                            color: _favorite ? scheme.primary : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const LiquidGlassButton(
                          tooltip: '暂不可用',
                          onPressed: null,
                          child: Icon(Icons.download, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  // 外层多留 8 像素绘制空间，按压放大不截断；横向依然裁剪。
                  SizedBox(
                    height: 60,
                    child: ClipRect(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: ListView.separated(
                          clipBehavior: Clip.none,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: _categories.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, i) => LiquidGlassButton(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            showShadow: false,
                            selectedColor: i == _selected
                                ? scheme.primary.withValues(alpha: .12)
                                : null,
                            onPressed: () => setState(() => _selected = i),
                            child: Text(
                              _categories[i],
                              style: TextStyle(
                                color: i == _selected
                                    ? scheme.primary
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
