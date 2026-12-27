class_name FighterInput
## 一帧里一位玩家按了什么。规则部分只认它，不直接读键盘，方便测试。

var move := 0            ## -1 左，0 不动，1 右
var jump := false        ## 这一帧刚按下
var jump_held := false   ## 一直按着，跳得更高
var slash := false
var throw := false
var dash := false
var blink := false       ## 瞬移到自己影子的位置
