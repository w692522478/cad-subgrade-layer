// 路基分层参数对话框 —— 参照 QTools.路基分层_V7.2（批量多断面图）界面复刻
// 编码要求：GBK + CRLF（AutoCAD 中文版 DCL 标准）

ljfc_main : dialog {
    label = "路基分层_V7.2 (批量多断面图)";
    : column {

        // ============ 【断面分层方式】 ============
        : boxed_row {
            label = " 【断面分层方式】 ";
            : toggle { key = "cb_batch"; label = "批量多断面图"; value = "1"; }
            : button { key = "btn_recognize"; label = "识别 / 图层设置..."; width = 24; }
            : text { label = "同断面多区域:"; width = 16; fixed_width = true; }
            : popup_list { key = "pop_multi"; width = 18; }
            : button { key = "btn_first"; label = "首层填筑设置"; width = 18; }
        }

        // ============ 【区域扣除】 ============
        : boxed_row {
            label = " 【区域扣除】 ";
            : toggle { key = "cb_deduct"; label = "扣除挡墙等闭合区域"; value = "1"; }
            : text { label = "扣除区域图层:"; width = 16; fixed_width = true; }
            : edit_box { key = "t_deduct_layer"; edit_width = 30; value = "挡墙块"; }
        }

        : row {

            // ============ 左栏 ============
            : boxed_column {
                label = " ";
                width = 50;
                fixed_width = true;

                : boxed_row {
                    label = " 【标注和提取位置】 ";
                    : radio_button { key = "rb_mode1"; label = "左中右、交点"; value = "1"; }
                    : radio_button { key = "rb_mode2"; label = "左中右、交点、节点"; value = "0"; }
                }

                : boxed_column {
                    label = " 【层数、层厚设置】 ";
                    : row {
                        : button { key = "b96"; label = "96"; width = 4; fixed_width = true; }
                        : text { label = "区层厚配置:"; width = 13; fixed_width = true; }
                        : edit_box { key = "t96"; edit_width = 18; value = "0.3*2+0.2"; }
                        : text { label = "颜色号:"; width = 8; fixed_width = true; }
                        : edit_box { key = "c96"; edit_width = 4; value = "1"; }
                    }
                    : row {
                        : button { key = "b95"; label = "95"; width = 4; fixed_width = true; }
                        : text { label = "区层厚配置:"; width = 13; fixed_width = true; }
                        : edit_box { key = "t95"; edit_width = 18; value = ""; }
                        : text { label = "颜色号:"; width = 8; fixed_width = true; }
                        : edit_box { key = "c95"; edit_width = 4; value = "6"; }
                    }
                    : row {
                        : button { key = "b94"; label = "94"; width = 4; fixed_width = true; }
                        : text { label = "区层厚配置:"; width = 13; fixed_width = true; }
                        : edit_box { key = "t94"; edit_width = 18; value = "0.2*2+0.3"; }
                        : text { label = "颜色号:"; width = 8; fixed_width = true; }
                        : edit_box { key = "c94"; edit_width = 4; value = "2"; }
                    }
                    : row {
                        : button { key = "b93"; label = "93"; width = 4; fixed_width = true; }
                        : text { label = "区层厚:"; width = 13; fixed_width = true; }
                        : edit_box { key = "t93"; edit_width = 18; value = "0.3"; }
                        : text { label = "颜色号:"; width = 8; fixed_width = true; }
                        : edit_box { key = "c93"; edit_width = 4; value = "3"; }
                    }
                    : row {
                        : toggle { key = "cb_random"; label = "区间随机厚度"; value = "0"; }
                        : text { label = "最小:"; width = 6; fixed_width = true; }
                        : edit_box { key = "t_rand_min"; edit_width = 6; value = "0.25"; }
                        : text { label = "最大:"; width = 6; fixed_width = true; }
                        : edit_box { key = "t_rand_max"; edit_width = 6; value = "0.3"; }
                    }
                }

                : boxed_column {
                    label = " 【93区层号】 ";
                    : radio_button {
                        key = "rb_lno_auto";
                        label = "按施工段自动确定（批量横断面）";
                        value = "1";
                    }
                    : row {
                        : radio_button { key = "rb_lno_top"; label = "指定顶层层号:"; value = "0"; }
                        : edit_box { key = "t_top_no"; edit_width = 8; value = "20"; }
                    }
                    : row {
                        : radio_button { key = "rb_lno_bot"; label = "指定底层层号:"; value = "0"; }
                        : edit_box { key = "t_bot_no"; edit_width = 8; value = "1"; }
                    }
                    : toggle { key = "cb_modify93"; label = "出图前修改93区实际层数和层厚"; value = "0"; }
                }
            }

            // ============ 右栏 ============
            : boxed_column {
                label = " 【其他参数设置】 ";
                width = 34;
                fixed_width = true;

                : row {
                    : text { label = "文字对正位置:"; width = 16; fixed_width = true; }
                    : popup_list { key = "pop_align"; width = 13; }
                }
                : row {
                    : text { label = "文字颜色号:"; width = 16; fixed_width = true; }
                    : edit_box { key = "t_text_color"; edit_width = 10; value = "4"; }
                }
                : row {
                    : text { label = "横向比例 1:"; width = 16; fixed_width = true; }
                    : edit_box { key = "t_scale_x"; edit_width = 10; value = "1000.0000"; }
                }
                : row {
                    : text { label = "纵向比例 1:"; width = 16; fixed_width = true; }
                    : edit_box { key = "t_scale_y"; edit_width = 10; value = "1000.0000"; }
                }
                : row {
                    : text { label = "偏距小数位数:"; width = 16; fixed_width = true; }
                    : edit_box { key = "t_dec_off"; edit_width = 10; value = "3"; }
                }
                : row {
                    : text { label = "高程小数位数:"; width = 16; fixed_width = true; }
                    : edit_box { key = "t_dec_elev"; edit_width = 10; value = "3"; }
                }
                : row {
                    : text { label = "坐标小数位数:"; width = 16; fixed_width = true; }
                    : edit_box { key = "t_dec_coord"; edit_width = 10; value = "3"; }
                }
                : row {
                    : text { label = "中线起始里程:"; width = 16; fixed_width = true; }
                    : edit_box { key = "t_sta_start"; edit_width = 10; value = "6700"; }
                }
                : row {
                    : text { label = "面积小数位数:"; width = 16; fixed_width = true; }
                    : edit_box { key = "t_dec_area"; edit_width = 10; value = "3"; }
                }

                : boxed_row {
                    label = " 【保存文件路径】 ";
                    : edit_box { key = "t_outdir"; edit_width = 20; value = ""; }
                    : button { key = "btn_browse"; label = "打开"; width = 8; }
                }

                : row {
                    : column {
                        : toggle { key = "cb_range"; label = "生成填筑范围线"; value = "1"; }
                        : toggle { key = "cb_coord"; label = "导出实地坐标"; value = "1"; }
                        : toggle { key = "cb_area";  label = "导出层面积"; value = "1"; }
                    }
                    : column {
                        : toggle { key = "cb_append"; label = "同名文件追加数据"; value = "0"; }
                        : toggle { key = "cb_midang"; label = "节点处角度居中"; value = "1"; }
                        : toggle { key = "cb_nozero"; label = "小数补零"; value = "1"; }
                    }
                }
                : toggle { key = "cb_export"; label = "导出成果表"; value = "1"; }
            }
        }

        : row {
            : button { key = "btn_default"; label = "恢复默认"; width = 14; }
            : button { key = "accept"; label = "确 定"; is_default = true; width = 14; }
            : button { key = "cancel"; label = "取 消"; is_cancel = true; width = 14; }
            : button { key = "btn_output"; label = "断面/输出设置..."; width = 20; }
            : button { key = "btn_help"; label = "帮助"; width = 10; }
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
    label = "路基分层 - 操作说明";
    : text { label = "【操作流程】(与 QTools V7.2 一致)"; }
    : text { label = "1. 输入 DM 或 LJFC 打开参数对话框"; }
    : text { label = "2. 断面分层方式: 勾选批量多断面图，点识别/图层设置指定图层"; }
    : text { label = "3. 区域扣除: 勾选后填写挡墙图层，自动扣除挡墙闭合区域"; }
    : text { label = "4. 设置 96/95/94/93 区层厚组合与颜色号"; }
    : text { label = "5. 框选断面，自动分层、标注并导出成果表"; }
    : text { label = ""; }
    : text { label = "【层厚组合】支持 0.3*2+0.2 = 0.3,0.3,0.2 三层"; }
    : text { label = "【93区层号】自动确定 / 指定顶层 / 指定底层，自下而上编号"; }
    : text { label = "【桩号识别】Kxxx+xxx 或纯数字 6700→K6+700，配合中线起始里程"; }
    : text { label = "【颜色号】1红 2黄 3绿 4青 5蓝 6洋红 7白"; }
    : ok_button { label = "关 闭"; width = 12; }
}
