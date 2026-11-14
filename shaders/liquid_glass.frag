#version 460 core
#include <flutter/runtime_effect.glsl>

// 前两个浮点及背景纹理由引擎提供，其余尺寸采用纹理比例，适配设备像素比。
uniform vec2 uSize;
uniform vec4 uSurface;
uniform vec4 uLens;
uniform float uPressed;
uniform float uDark;
uniform float uTint;
uniform float uClearEdge;
uniform sampler2D uBackdrop;
out vec4 fragColor;

float capsule(vec2 p, vec2 halfSize) {
  float radius = min(halfSize.x, halfSize.y);
  vec2 q = abs(p) - halfSize + radius;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

vec4 sampleBackdrop(vec2 point) {
  vec2 uv = clamp(point / uSize, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec4 backdropSample = texture(uBackdrop, uv);
  // 输入为预乘透明度；先还原颜色，避免透明边缘的单个色通道变暗成为青蓝色条。
  vec3 rgb = backdropSample.a > .001 ? backdropSample.rgb / backdropSample.a : vec3(uDark > .5 ? .08 : 1.0);
  return vec4(rgb, backdropSample.a);
}

// 窄边二次折返：正文主体单像，边缘形成随滚动压缩、分离的有意反像。
vec2 shellRefraction(vec2 point, vec2 local, vec2 halfSize, float scale) {
  float radius = min(halfSize.x, halfSize.y);
  vec2 q = abs(local) - halfSize + radius;
  vec2 cap = max(q, vec2(0.0));
  float distance = length(cap) + min(max(q.x, q.y), 0.0) - radius;
  float rim = clamp(1.0 + distance / (8.0 * scale), 0.0, 1.0);
  if (rim <= 0.0) return point;
  // 胶囊的解析法线只在边缘计算，静态中心继续直接采样。
  vec2 normal = length(cap) > .0001
      ? sign(local) * cap / length(cap)
      : q.x > q.y ? vec2(sign(local.x), 0.0) : vec2(0.0, sign(local.y));
  return point - normal * rim * rim * 16.0 * scale;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 halfSize = uSurface.zw * 0.5;
  float scale = min(uSurface.z, uSurface.w) / 64.0;
  vec2 center = uSurface.xy + halfSize;
  vec2 local = p - center;
  vec2 displaced = shellRefraction(p, local, halfSize, scale);
  if (uPressed <= 0.0) {
    vec4 color = sampleBackdrop(displaced);
    color.rgb = mix(color.rgb, vec3(uDark > .5 ? .08 : 1.0),
        ((uDark > .5 ? .05 : .025) + .65 * uTint * uTint) * (1.0 - uClearEdge));
    fragColor = vec4(color.rgb * color.a, color.a);
    return;
  }
  // 按压内收沿用原有法线；外壳窄边和透镜内部仍独立取景。
  vec2 e = vec2(max(scale, 0.5), 0.0);
  vec2 outerNormal = normalize(vec2(
    capsule(local + e.xy, halfSize) - capsule(local - e.xy, halfSize),
    capsule(local + e.yx, halfSize) - capsule(local - e.yx, halfSize)
  ) + vec2(0.0001));

  vec2 lensCenter = uSurface.xy + uLens.xy * uSurface.zw;
  vec2 lensHalf = uLens.zw * uSurface.zw * 0.5;
  vec2 lensLocal = p - lensCenter;
  float lensDistance = capsule(lensLocal, lensHalf);
  float inside = 1.0 - smoothstep(-scale, scale, lensDistance);
  vec2 lensNormal = normalize(vec2(
    capsule(lensLocal + e.xy, lensHalf) - capsule(lensLocal - e.xy, lensHalf),
    capsule(lensLocal + e.yx, lensHalf) - capsule(lensLocal - e.yx, lensHalf)
  ) + vec2(0.0001));
  // 整段圆弧参与折射，范围延伸到圆弧与直边的切点。
  float lensRadius = min(lensHalf.x, lensHalf.y);
  float lensRim = clamp(1.0 + lensDistance / max(lensRadius, scale), 0.0, 1.0);
  // 沿外壳法线等距收进，圆弧端头与上下边保持相同距离。
  // 收进量来自透镜相对外壳的凸出量，避免按比例压窄整段背景。
  float lensCross = uSurface.z > uSurface.w ? lensHalf.y : lensHalf.x;
  float bulge = max(0.0, lensCross - min(halfSize.x, halfSize.y));
  vec2 crossAxis = uSurface.z > uSurface.w ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
  vec2 mainAxis = vec2(1.0) - crossAxis;
  float capDepth = dot(lensHalf - abs(lensLocal), mainAxis);
  // 接头过渡长度减半且保持中心位置；最外端仍接原壳边，不另画第二个圆弧。
  float joinBlend = smoothstep(lensRadius * .675, lensRadius * .925, capDepth);
  // 整段真实端头采用相同内收量，不能按法线方向插值，否则上下圆弧会凹凸。
  float shellCapStart = dot(halfSize, mainAxis) - dot(halfSize, crossAxis);
  float shellCapPosition = dot(abs(local), mainAxis);
  float shellCap = smoothstep(shellCapStart - 12.0 * scale, shellCapStart, shellCapPosition);
  // 前缘越过直线尽头约 4 个逻辑像素后才启动，随后平滑进入端头内收。
  float lensFront = abs(dot(lensCenter - center, mainAxis)) + dot(lensHalf, mainAxis);
  float capReached = smoothstep(shellCapStart + 4.0 * scale,
      shellCapStart + 12.0 * scale, lensFront);
  shellCap *= capReached;
  // 仅在直边接入处拉出玻璃颈；端头和透镜中心不参与粘连变形。
  float neck = 4.0 * joinBlend * (1.0 - joinBlend) * (1.0 - shellCap) * uPressed;
  float inset = bulge * mix(joinBlend, 1.0, shellCap) - bulge * .22 * neck;
  // 上下窄边恢复折返拉伸；底板层输入磨砂，窄边层输入保持清晰。
  float crossRim = clamp(1.0 + lensDistance / (8.0 * scale), 0.0, 1.0);
  vec2 lensRay = p + outerNormal * inset
      - lensNormal * crossAxis * crossRim * crossRim * 7.5 * scale * uPressed;
  vec2 insetHalf = max(halfSize - vec2(inset), vec2(scale));
  float shellDistance = capsule(local, insetHalf);
  float shellMask = 1.0 - smoothstep(-2.0 * scale, 2.0 * scale, shellDistance);
  // 材质按真实内收壳边交接，不能按滑块自身缩一圈，否则底板会变成独立白卡片。
  float clearMask = inside * uPressed * smoothstep(-1.5 * scale, .35 * scale, shellDistance);
  vec2 centerRay = lensCenter + lensLocal * (1.0 - .14 * uPressed)
      - lensNormal * (vec2(1.0) - crossAxis) * smoothstep(0.0, 1.0, lensRim)
      * 17.0 * uPressed * scale;
  // 宽而连续的曲面将中心放大过渡到壳边折射，不在内缘直接截断采样。
  float shellTransition = smoothstep(-10.0 * scale, -2.0 * scale, shellDistance);
  vec2 refracted = mix(centerRay, lensRay, shellTransition * uPressed);
  displaced = mix(displaced, refracted, inside);
  // 底板层采样已磨砂的内容，独立窄边层采样原页面，不重复叠加磨砂。
  vec4 color = sampleBackdrop(displaced);
  // 壳边使用中心连续填满的柔和厚边，不再叠出夹着亮缝的两条细线。
  float edgeWidth = mix(1.1, 1.35, neck) * scale;
  float frameImage = 1.0 - smoothstep(.35 * scale, max(edgeWidth, .5),
      abs(shellDistance));
  // 所有通道共用同一采样位置，保留折射但完全关闭色散。
  float glassMask = mix(1.0, shellMask, inside * uPressed);
  color.rgb = mix(color.rgb, vec3(uDark > .5 ? .08 : 1.0),
      ((uDark > .5 ? .05 : .025) + .65 * uTint * uTint) * glassMask * (1.0 - uClearEdge));
  // 外壳尚未进入背景纹理，解析重建清晰轮廓，不叠加彩边。
  color.rgb = mix(color.rgb, vec3(uDark > .5 ? .78 : .35),
      frameImage * inside * .12 * uPressed);
  // 接头沿用同一厚边的形变，不另画内侧亮线，避免形成空心管状轮廓。
  // 高光只使用本层已经完成磨砂与着色的材质，不能另开清透环读取原始页面。
  float rimProfile = exp(-pow((lensDistance + .8 * scale) / max(.65 * scale, .35), 2.0));
  if (rimProfile * uPressed > .001) {
    float luminance = dot(color.rgb, vec3(.2126, .7152, .0722));
    vec3 rimColor = mix(color.rgb, vec3(mix(.88, .48, smoothstep(.35, .8, luminance))), .22);
    color.rgb = mix(color.rgb, rimColor, rimProfile * .68 * uPressed);
  }
  // 极淡内缘高光保留表面厚度，主体颜色仍由内容决定。
  float innerEdge = exp(-pow((lensDistance + 1.5 * scale) / max(scale, .5), 2.0));
  color.rgb += vec3(innerEdge * inside * .012 * uPressed);
  // 清透层完整铺底，磨砂层只按真实壳边渐入；过渡处不会混入未折射的原页面。
  float outputAlpha = color.a * mix(1.0 - clearMask, 1.0, uClearEdge);
  fragColor = vec4(color.rgb * outputAlpha, outputAlpha);
}
