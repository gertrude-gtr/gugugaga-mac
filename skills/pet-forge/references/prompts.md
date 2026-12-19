# 让一张参考图动起来 · Prompt library

按需选用。用具体内容替换方括号。每次生成都附定妆图，其次才是分镜或前后两帧。先检查输出的实际像素和透明通道。提示词本身无法保证网格准确。

Use the same approved full-body reference throughout. Replace the bracketed details. Add adjacent frames when inbetweening. Verify the returned grid and alpha channel before use.

## 01　定妆 · Model sheet

> 以[参考 A]为脸和轮廓，[参考 B]只看材质。画一只完整的[角色]，中立站姿，视线[方向]。保留[头身关系]、[特征一]和[不可镜像的配件]。缺失的下半身按[设计假设]补全。按 108 pt 下仍可辨认的大小画眼睛和关键物件。单一视角，柔和的[方向]光，脚底在同一水平线。四周保留动作余量。单张透明 PNG，无地面、文字或投影。

> Draw one full-body neutral pose of [character]. Use A for identity and silhouette, B only for material. Preserve [proportions], [signature feature] and [asymmetric detail]. Complete the unseen area using [design assumption]. Keep the eyes and prop legible at 108 pt. Fixed view, soft light from [direction], level feet, room to move on all sides. Transparent PNG without ground, text or cast shadow.

## 02　表情试验 · Expression test

> 保持镜头、身体比例与配饰位置。画四格[发现东西 → 心虚 → 装无辜 → 忍不住笑]。只让眼皮、瞳孔、嘴角和[角色特有部位]改变。第二格先移开视线，第三格停住。每格缩小后仍能看清眼神差异。按 2 列 2 行等分，透明底，不画格线。

> Keep the camera, body proportions and accessories fixed. Draw [notice → feel guilty → play innocent → break into a smile] in a transparent 2 × 2 grid. Move only the eyelids, pupils, mouth corners and [expressive feature]. Look away before freezing. Make each gaze legible when small. No drawn grid lines.

## 03　关键姿势 · Key poses

> 参照定妆图，在[列]列[行]行等宽等高透明画格中，从左到右、从上到下画[逐格描述]。摄像机固定。每格沿用相同的比例和落地线，离地只发生在[帧号]。按[支撑点]发力，让[耳朵或道具]稍晚跟上。为最高和最宽的姿势留空间。每格一个完整姿势，透明间隔，不画编号或跨格阴影。

> Use [columns] × [rows] equal transparent cells in reading order for [pose list]. Lock the camera, scale and ground line. Only [frames] leave the ground. Push from [contact point], with [ears or prop] following a beat later. Fit the widest and tallest poses with clear gutters. One complete pose per tile, no numbering or shared shadows.

噗芽例句 · Pip example

> 以 reference.png 为准，4 列 3 行。深青色梨形小鸟，奶油脸、橙脚、头顶两叶。第一行站稳、眯眼、吸气后仰、压低蓄力。第二行打喷嚏离地、开花腾空、蹲扁落地、回弹。第三行愣住、抬眼找花、捧脸笑、花缩成小苞。只有第 5、6 格双脚离地。保留左右叶片的深浅差异。

## 04　补中间帧 · Inbetween

> 参考 A 与 B，在二者之间只补[数量]个姿势。[支撑脚]保持接触，[移动脚]沿弧线抬起并落地。让重心先向支撑侧转移。道具保持相同尺寸和握点。输出中间帧，保持原画格尺寸和原视点。

> Draw only [number] intermediate poses between A and B. Keep [support foot] planted. Shift weight toward it before [moving foot] lifts in an arc. Maintain the same prop dimensions, grip, cell size and viewpoint.

## 05　定点返工 · Repair

> 仅处理第[编号]格的[具体问题]。参考前后帧恢复[五官比例、道具左右或接触点]。保留原表情和发力方向。单独交付这一格，同尺寸透明底，保持主体相对画格的位置。

> Repair [specific defect] in frame [number] using its neighbors for [proportions, prop side or contact]. Preserve the expression and force direction. Return only this tile with the same transparent canvas and subject position.

脚底偶尔升高时，先对照动作意图。像噗芽起跳那两格就应当保留高度差。对非等分图集先标实际裁切框，避免把错误的切片当作坏图重画。

Check intentional lifts before correcting foot drift. Pip's two airborne frames should stay raised. For irregular layouts verify the source rectangles before asking for a redraw.
