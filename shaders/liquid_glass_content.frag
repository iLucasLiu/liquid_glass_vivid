#version 460 core
#include <flutter/runtime_effect.glsl>

// 完整图标纹理由组件缓存，所有尺寸使用导航局部坐标。
uniform vec2 uSize;
uniform vec4 uSurface;
uniform vec4 uLens;
uniform float uStrength;
uniform float uDark;
uniform vec3 uItemLayout;
// 内边距、图标相对标签组合中心的偏移，由同一份 Dart 几何参数传入。
uniform vec2 uContentLayout;
uniform sampler2D uContents;
out vec4 fragColor;

float capsule(vec2 p, vec2 h) {
  float r = min(h.x, h.y);
  vec2 q = abs(p) - h + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// 输入裁剪之外视为透明，不重复最边缘的像素，避免边缘像素被重复拉长。
vec4 sampleContent(vec2 uv) {
  vec2 pixels = min(uv, vec2(1.0) - uv) * uSize;
  float coverage = smoothstep(0.0, 2.0, min(pixels.x, pixels.y));
#ifdef IMPELLER_TARGET_OPENGLES
  // GLES 的缓存纹理原点与 Flutter 页面相反，取样前统一方向，避免字形上下倒置。
  uv.y = 1.0 - uv.y;
#endif
  return texture(uContents, clamp(uv, vec2(0.0), vec2(1.0))) * coverage;
}

// 胶囊法线共用一套几何；主轴保留原有拉伸，斜向只在进入圆弧后逐步展开。
vec2 contentBend(vec2 local, vec2 halfSize, vec2 center, vec2 mainAxis, float scale) {
  float radius = min(halfSize.x, halfSize.y);
  vec2 crossAxis = vec2(1.0) - mainAxis;
  vec2 cap = max(abs(local) - halfSize + radius, vec2(0.0));
  vec2 curved = sign(local) * cap;
  float straight = max(0.0, dot(halfSize, mainAxis) - radius);
  float rounding = min(radius * .25, straight * .5);
  if (rounding > .0001) {
    // 将中央直段的硬零法线接成轻微曲率，圆形侧栏无需补偿；外侧仍沿原圆弧展开。
    float mainLocal = dot(local, mainAxis);
    float gap = abs(mainLocal) - straight;
    float softened = .5 * (gap + sqrt(gap * gap + rounding * rounding));
    float direction = mainLocal / sqrt(mainLocal * mainLocal + rounding * rounding);
    curved = mainAxis * direction * softened + crossAxis * dot(local, crossAxis);
  }
  float radial = length(curved);
  vec2 normal = radial > .0001 ? curved / radial
      : crossAxis * (dot(local, crossAxis) < 0.0 ? -1.0 : 1.0);
  float distance = capsule(local, halfSize);
  float rim = clamp(radial / max(radius, scale), 0.0, 1.0);
  float crossRim = clamp(1.0 + distance / (8.0 * scale), 0.0, 1.0);
  float curvedRim = smoothstep(0.0, 1.0, rim);
  // 斜向与横向共用圆弧轮廓，横向仍更强，不另加覆盖整枚图标的竖向透镜。
  float arc = smoothstep(0.0, radius * .35, dot(abs(curved), mainAxis));
  vec2 power = mainAxis * 18.0 * curvedRim
      + crossAxis * mix(6.08 * crossRim * crossRim, 5.0 * curvedRim, arc);
  vec2 shellHalf = uSurface.zw * .5;
  float capPosition = dot(abs(center + local - uSurface.xy - shellHalf), mainAxis);
  float endCap = smoothstep(dot(shellHalf, mainAxis) - 6.0 * scale,
      dot(shellHalf, mainAxis) - 2.0 * scale, capPosition);
  return normal * power * scale * (1.0 - .85 * endCap);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 center = uSurface.xy + uLens.xy * uSurface.zw;
  vec2 halfSize = uLens.zw * uSurface.zw * 0.5;
  vec2 local = p - center;
  float scale = min(uSurface.z, uSurface.w) / 64.0;
  float distance = capsule(local, halfSize);
  vec2 crossAxis = uSurface.z > uSurface.w ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
  vec2 mainAxis = vec2(1.0) - crossAxis;
  float zoom = 1.0 - .14 * uStrength;
  vec2 source = center + local * zoom
      - contentBend(local, halfSize, center, mainAxis, scale) * uStrength;
  float itemCoverage = 1.0;
  if (uItemLayout.x >= 2.0) {
    float segment = (dot(uSurface.zw, mainAxis) - 2.0 * uContentLayout.x) / uItemLayout.x;
    float index = clamp(floor((dot(p - uSurface.xy, mainAxis) - uContentLayout.x) / segment),
        0.0, uItemLayout.x - 1.0);
    vec2 anchor = uSurface.xy + uSurface.zw * .5;
    anchor += mainAxis * (uContentLayout.x + (index + .5) * segment - dot(uSurface.zw * .5, mainAxis));
    anchor.y -= uItemLayout.y * uContentLayout.y;
    vec2 anchorLocal = anchor - center;
    float anchorMain = dot(anchorLocal, mainAxis);
    float anchorCross = dot(anchorLocal, crossAxis);
    float radius = min(halfSize.x, halfSize.y);
    float reach = max(0.0, dot(halfSize, mainAxis) - radius)
        + sqrt(max(0.0, radius * radius - anchorCross * anchorCross));
    vec2 edgeLocal = mainAxis * sign(anchorMain) * reach + crossAxis * anchorCross;
    float sampledReach = dot(edgeLocal * zoom
        - contentBend(edgeLocal, halfSize, center, mainAxis, scale) * uStrength,
        mainAxis * sign(anchorMain));
    // 按实际图标盒子的覆盖比例开窗，四分之一覆盖时能取到边缘笔画。
    float iconExtent = max(uItemLayout.z, scale);
    float overlap = clamp((reach + iconExtent * .5 - abs(anchorMain)) / iconExtent, 0.0, 1.0);
    float opening = abs(anchorCross) < radius ? smoothstep(.10, .25, overlap) : 0.0;
    // 平滑正部代替 max 截断，并减去中心基线，令补偿在中心归零且交接速度连续。
    // 同一项内部仍只平移取景，保留圆弧原有的空间拉伸，避免再次挤压字形。
    float transition = iconExtent * .20;
    float gap = abs(anchorMain) - sampledReach;
    float positive = .5 * (gap + sqrt(gap * gap + transition * transition));
    float baseline = .5 * (-sampledReach
        + sqrt(sampledReach * sampledReach + transition * transition));
    float extension = (positive - baseline)
        * (1.0 - zoom * .26) * opening * uStrength;
    source += mainAxis * sign(anchorMain) * extension;
    // 项间空白处切换窗口，禁止跨窗口采到另一项而生成第二份字形。
    float margin = segment * .5 - abs(dot(source - anchor, mainAxis));
    itemCoverage = smoothstep(0.0, scale, margin);
  }
  // 使用真实字形的预乘透明度，不分离颜色通道，也不补白，以免产生黄色补色晕。
  vec4 glyph = sampleContent(source / uSize) * itemCoverage;
  vec2 cap = max(abs(local) - halfSize + min(halfSize.x, halfSize.y), vec2(0.0));
  float arcFacing = smoothstep(0.0, .25, dot(cap, mainAxis) / max(length(cap), .0001));
  float crossMargin = dot(halfSize - abs(local), crossAxis);
  float softness = mix(uDark > .5 ? 3.2 : 3.0, 1.0, arcFacing);
  float coverage = smoothstep(0.0, softness * scale, -distance)
      * smoothstep(.5 * scale, 2.0 * scale, crossMargin);
  fragColor = glyph * mix(1.0, coverage, uStrength);
}
