// LJFC.DCL —— 路基分层插件参数对话框
// 配套主程序 ljfc.lsp

ljfc_main : dialog {
    label = "路基分层 - 参数设置";
    : boxed_row {
        label = "基本参数";
        : column {
            : edit_box {
                label = "分层厚度(m):";
                key = "t_layer";
                edit_width = 10;
                value = "0.3";
                mnemonic = "T";
            }
            : edit_box {
                label = "桩号:";
                key = "t_station";
                edit_width = 16;
                value = "K0+000";
                mnemonic = "S";
            }
        }
        : column {
            : edit_box {
                label = "层名前缀:";
                key = "t_prefix";
                edit_width = 10;
                value = "第";
            }
            : edit_box {
                label = "层名后缀:";
                key = "t_suffix";
                edit_width = 10;
                value = "层";
            }
        }
    }

    : boxed_row {
        label = "中桩与提取";
        : column {
            : toggle {
                label = "自动取中桩(路床顶中点)";
                key = "cb_auto_center";
                value = "1";
            }
            : edit_box {
                label = "中桩X(自动时忽略):";
                key = "t_center_x";
                edit_width = 12;
                value = "0";
            }
        }
        : column {
            : text { label = "提取位置:"; }
            : checkbox {
                label = "左交点";
                key = "cb_left";
                value = "1";
            }
            : checkbox {
                label = "中桩";
                key = "cb_mid";
                value = "1";
            }
            : checkbox {
                label = "右交点";
                key = "cb_right";
                value = "1";
            }
            : checkbox {
                label = "区顶线节点";
                key = "cb_node";
                value = "0";
            }
        }
    }

    : boxed_row {
        label = "输出选项";
        : column {
            : toggle { label = "绘制分层线"; key = "cb_draw"; value = "1"; }
            : toggle { label = "自动标注"; key = "cb_annotate"; value = "1"; }
        }
        : column {
            : toggle { label = "导出数据CSV"; key = "cb_export"; value = "1"; }
            : button { key = "btn_browse"; label = "选择输出目录..."; width = 20; }
            : text { key = "t_path"; label = ""; width = 30; }
        }
    }

    : boxed_row {
        label = "图层设置";
        : edit_box { label = "分层线图层:"; key = "t_layer_line"; edit_width = 14; value = "LJFC-LINE"; }
        : edit_box { label = "标注图层:"; key = "t_layer_text"; edit_width = 14; value = "LJFC-TEXT"; }
    }

    : boxed_row {
        : button { key = "accept"; label = "确定"; is_default = true; width = 12; }
        : button { key = "cancel"; label = "取消"; is_cancel = true; width = 12; }
        : button { key = "btn_help"; label = "帮助"; width = 12; }
    }
}

ljfc_help : dialog {
    label = "路基分层 - 帮助";
    : text {
        label = "操作步骤（与 qtools 路基分层一致）：";
    }
    : text { label = "1. 执行 LJFC 命令，打开参数对话框"; }
    : text { label = "2. 设置分层厚度、桩号等参数"; }
    : text { label = "3. 拾取区顶线（填方区顶面多段线）"; }
    : text { label = "4. 程序自动绘制分层线、标注并提取数据"; }
    : text { label = ""; }
    : text { label = "区顶线：路床顶+边坡组成的填方区顶面轮廓线"; }
    : text { label = "分层线：自路床顶高程每降一个层厚画一条水平线"; }
    : text { label = "层面积：梯形法 (上宽+下宽)/2*层厚"; }
    : text { label = "偏距：提取点X - 中桩X（左负右正）"; }
    : ok_button { label = "关闭"; }
}
