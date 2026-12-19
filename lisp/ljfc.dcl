// 路基横断面分层 V8.0 —— 参照「分层工具3.0 / 3.3」界面复刻
// 编码要求：GBK + CRLF（AutoCAD 中文版 DCL 标准）

ljfc_main : dialog {
    label = "路基横断面分层3.3（微信QQ：363842918）";
    : column {

        // ============ 【分层线设置】 ============
        : boxed_column {
            label = "分层线设置";

            : boxed_radio_row {
                : radio_button { key = "rb_slope2"; label = "横坡为双面坡"; value = "1"; }
                : radio_button { key = "rb_slope1"; label = "横坡为单面坡"; value = "0"; }
            }
            : row {
                : text { label = "左幅坡度"; width = 10; fixed_width = true; }
                : edit_box { key = "t_slope_l"; edit_width = 8; value = "-2"; }
                : text { label = "右幅坡度"; width = 10; fixed_width = true; }
                : edit_box { key = "t_slope_r"; edit_width = 8; value = "-2"; }
            }
            : row {
                : text { label = "横向比例"; width = 10; fixed_width = true; }
                : edit_box { key = "t_scale_x"; edit_width = 8; value = "1"; }
                : text { label = "纵向比例"; width = 10; fixed_width = true; }
                : edit_box { key = "t_scale_y"; edit_width = 8; value = "1"; }
            }
            : row {
                : text { label = "93区层厚(cm)"; width = 13; fixed_width = true; }
                : edit_box { key = "t93cm"; edit_width = 8; value = "25"; }
                : text { label = "结构层厚(m)"; width = 13; fixed_width = true; }
                : edit_box { key = "t_struct"; edit_width = 8; value = "0.68"; }
            }
            : row {
                : toggle { key = "cb_c96"; label = "自定义96区层厚cm"; width = 20; fixed_width = true; }
                : edit_box { key = "t_c96"; edit_width = 20; value = "20,20,20,20"; }
            }
            : row {
                : toggle { key = "cb_c94"; label = "自定义94区层厚cm"; width = 20; fixed_width = true; }
                : edit_box { key = "t_c94"; edit_width = 20; value = "23,23,24"; }
            }
            : row {
                : toggle { key = "cb_c93"; label = "自定义93区层厚cm"; value = "1"; width = 20; fixed_width = true; }
                : edit_box { key = "t_c93"; edit_width = 20; value = "25,25,25,25"; }
            }
            : row {
                : toggle { key = "cb_midoff"; label = "参照距路中偏距(左负右正)"; value = "1"; width = 26; fixed_width = true; }
                : edit_box { key = "t_midoff"; edit_width = 10; value = "0"; }
            }
            : row {
                : toggle { key = "cb_keepref"; label = "保存参照线对象"; value = "1"; width = 18; fixed_width = true; }
                : toggle { key = "cb_uniform"; label = "统一层厚分层"; width = 16; fixed_width = true; }
            }
        }

        // ============ 【数据导出设置】 ============
        : boxed_column {
            label = "数据导出设置";
            : boxed_radio_row {
                : radio_button { key = "rb_zone_all"; label = "所有区"; value = "1"; }
                : radio_button { key = "rb_zone_96"; label = "96区"; value = "0"; }
                : radio_button { key = "rb_zone_94"; label = "94区"; value = "0"; }
                : radio_button { key = "rb_zone_93"; label = "93区"; value = "0"; }
            }
            : row {
                : text { label = "本次横断面段落内93区最大层数"; width = 28; fixed_width = true; }
                : edit_box { key = "t_max93"; edit_width = 10; value = ""; }
            }
            : row {
                : toggle { key = "cb_singlepick"; label = "单选方式选择分层线"; width = 26; fixed_width = true; }
                : toggle { key = "cb_bylayer"; label = "图层为分层线"; value = "1"; width = 16; fixed_width = true; }
            }
        }

        // ============ 主功能按钮（同 3.0/3.3 界面） ============
        : row {
            : button { key = "btn_draw"; label = "画分层线"; width = 14; }
            : button { key = "btn_ref"; label = "参照线分层"; width = 14; }
            : button { key = "btn_extract"; label = "提取数据"; width = 14; }
            : button { key = "btn_data"; label = "出资料"; width = 14; }
        }

        // ============ 保留的设置入口 ============
        : row {
            : button { key = "btn_recognize"; label = "识别/图层设置"; width = 16; }
            : button { key = "btn_output"; label = "断面/输出设置"; width = 16; }
            : button { key = "btn_first"; label = "首层填筑设置"; width = 16; }
            : button { key = "btn_default"; label = "恢复默认"; width = 10; }
            : button { key = "btn_help"; label = "帮助"; width = 8; }
            : button { key = "cancel"; label = "取 消"; is_cancel = true; width = 8; }
        }
    }
}

// ---------- 识别 / 图层设置 ----------
ljfc_recognize : dialog {
    label = "识别 / 图层设置";
    : text { label = "识别顺序：①设计顶面线 → ②原地面线 → ③设计顶标高 → ④里程桩号 → ⑤道路中线"; }
    : boxed_column {
        label = " 【①设计顶面多段线】 ";
        : row {
            : text { label = "顶面线图层:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_top_line_layer"; edit_width = 20; value = ""; }
            : button { key = "btn_pick_top"; label = "拾取"; width = 8; }
        }
    }
    : boxed_column {
        label = " 【②原地面线】 ";
        : row {
            : text { label = "地面线图层:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_ground_layer"; edit_width = 20; value = ""; }
            : button { key = "btn_pick_ground"; label = "拾取"; width = 8; }
        }
    }
    : boxed_column {
        label = " 【③设计顶标高 / ④里程桩号】 ";
        : row {
            : text { label = "顶标高文字图层:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_elev_layer"; edit_width = 20; value = ""; }
            : button { key = "btn_pick_elev"; label = "拾取"; width = 8; }
        }
        : row {
            : text { label = "桩号文字图层:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_sta_layer"; edit_width = 20; value = ""; }
            : button { key = "btn_pick_sta"; label = "拾取"; width = 8; }
        }
    }
    : boxed_column {
        label = " 【⑤道路中线（偏距基准）】 ";
        : row {
            : text { label = "中线图层:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_mid_layer"; edit_width = 20; value = ""; }
            : button { key = "btn_pick_mid"; label = "拾取"; width = 8; }
        }
        : text { label = "中线作为中桩(偏距0点)；留空则用顶面线顶点均值"; }
    }
    : boxed_column {
        label = " 【识别参数】 ";
        : row {
            : text { label = "文字识别半径(m):"; width = 16; fixed_width = true; }
            : edit_box { key = "t_sta_radius"; edit_width = 10; value = "15"; }
        }
        : text { label = "说明: 拾取按钮点选图中对象，自动读取其图层名"; }
        : text { label = "图层留空时按框选对象识别"; }
    }
    : row {
        : button { key = "accept"; label = "确 定"; is_default = true; width = 14; }
        : button { key = "cancel"; label = "取 消"; is_cancel = true; width = 14; }
    }
}

// ---------- 首层填筑设置 ----------
ljfc_first : dialog {
    label = "首层填筑设置";
    : boxed_column {
        label = " 【首层参数】 ";
        : row {
            : text { label = "首层顶高程:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_first_top"; edit_width = 12; value = ""; }
            : text { label = "留空=自动取区顶高程"; }
        }
        : row {
            : text { label = "首层底高程:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_first_bot"; edit_width = 12; value = ""; }
        }
        : row {
            : text { label = "首层编号:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_first_no"; edit_width = 12; value = "1"; }
        }
    }
    : text { label = "说明: 用于指定填筑起始高程；留空则由断面最高点自动推算"; }
    : row {
        : button { key = "accept"; label = "确 定"; is_default = true; width = 14; }
        : button { key = "cancel"; label = "取 消"; is_cancel = true; width = 14; }
    }
}

// ---------- 断面与输出设置（二级对话框） ----------
ljfc_output : dialog {
    label = "断面与输出设置";
    : boxed_column {
        label = " 【桩号识别】 ";
        : row {
            : text { label = "起始桩号:"; width = 14; fixed_width = true; }
            : edit_box { key = "t_station"; edit_width = 16; value = "K0+000"; }
            : text { label = "桩号增量(m):"; width = 15; fixed_width = true; }
            : edit_box { key = "t_step"; edit_width = 10; value = "20"; }
        }
        : text { label = "说明: 优先从断面附近文字识别 Kxxx+xxx 或 6700 格式，否则按起始桩号+增量编号"; }
    }
    : boxed_column {
        label = " 【成果输出】 ";
        : row {
            : text { label = "输出目录:"; width = 14; fixed_width = true; }
            : edit_box { key = "t_outdir2"; edit_width = 34; value = ""; }
            : button { key = "btn_browse2"; label = "浏览..."; width = 12; }
        }
        : row {
            : text { label = "分层线图层:"; width = 14; fixed_width = true; }
            : edit_box { key = "t_layer_line"; edit_width = 16; value = "LJFC-LINE"; }
            : text { label = "标注图层:"; width = 14; fixed_width = true; }
            : edit_box { key = "t_layer_text"; edit_width = 16; value = "LJFC-TEXT"; }
        }
        : row {
            : text { label = "文字高度:"; width = 14; fixed_width = true; }
            : edit_box { key = "t_text_h"; edit_width = 10; value = "0.3"; }
            : toggle { key = "cb_draw"; label = "绘制分层线"; value = "1"; }
            : toggle { key = "cb_annotate"; label = "自动标注"; value = "1"; }
        }
    }
    : row {
        : button { key = "accept"; label = "确 定"; is_default = true; width = 14; }
        : button { key = "cancel"; label = "取 消"; is_cancel = true; width = 14; }
    }
}

// ---------- 帮助 ----------
ljfc_help : dialog {
    label = "路基横断面分层 - 操作说明";
    : text { label = "【操作流程】(与分层工具3.0/3.3 一致)"; }
    : text { label = "1. 输入 DM 或 LJFC 打开「分层线设置」面板"; }
    : text { label = "2. 识别/图层设置：①顶面线 ②地面线 ③顶标高 ④桩号 ⑤中线"; }
    : text { label = "3. 填 93区层厚(cm)、结构层厚(m)；勾选自定义xx区层厚可自定义每层厚"; }
    : text { label = "4. 点 画分层线 / 参照线分层 生成；提取数据 / 出资料 导出成果表"; }
    : text { label = ""; }
    : text { label = "【自定义层厚】半角逗号分隔，单位cm，如 20,20,20,20 或 25*4"; }
    : text { label = "【93区自定义分层】勾选后按自定义序列分层，序列用完按末层厚续分"; }
    : text { label = "【93区最大层数】限制本段落93区层数，末层自动补足到地面线"; }
    : text { label = "【结构层厚】需要扣除的路面结构层厚度，分层从路基顶开始；填0不扣除"; }
    : text { label = "【统一层厚分层】所有分区按93区层厚分层"; }
    : text { label = "【颜色号】1红(96区) 5蓝(94区) 3绿(93区) 4青 6洋红 7白"; }
    : text { label = "【桩号识别】Kxxx+xxx 或纯数字 6700→K6+700"; }
    : ok_button { label = "关 闭"; width = 12; }
}
