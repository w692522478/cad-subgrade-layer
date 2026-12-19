// 路基分层参数对话框 —— 参照 QTools.路基分层_V4.0 界面 1:1 复刻
// 编码要求：GBK + CRLF（AutoCAD 中文版 DCL 标准）

ljfc_main : dialog {
    label = "路基分层_V4.0 (QTools 操作复刻)";
    : row {

        // ============ 左栏 ============
        : boxed_column {
            label = " ";
            width = 48;
            fixed_width = true;

            : boxed_row {
                label = " 【标注和提取位置】 ";
                : radio_button {
                    key = "rb_mode1";
                    label = "左中右、交点";
                    value = "1";
                }
                : radio_button {
                    key = "rb_mode2";
                    label = "左中右、交点、节点";
                    value = "0";
                }
            }

            : boxed_column {
                label = " 【层数、层厚设置】 ";
                : row {
                    : button { key = "b96"; label = "96"; width = 4; fixed_width = true; }
                    : text { label = "区层厚配置:"; width = 13; fixed_width = true; }
                    : edit_box { key = "t96"; edit_width = 19; value = "0.2+0.2+0.2+0.2"; }
                    : text { label = "颜色号:"; width = 8; fixed_width = true; }
                    : edit_box { key = "c96"; edit_width = 4; value = "1"; }
                }
                : row {
                    : button { key = "b95"; label = "95"; width = 4; fixed_width = true; }
                    : text { label = "区层厚配置:"; width = 13; fixed_width = true; }
                    : edit_box { key = "t95"; edit_width = 19; value = ""; }
                    : text { label = "颜色号:"; width = 8; fixed_width = true; }
                    : edit_box { key = "c95"; edit_width = 4; value = "6"; }
                }
                : row {
                    : button { key = "b94"; label = "94"; width = 4; fixed_width = true; }
                    : text { label = "区层厚配置:"; width = 13; fixed_width = true; }
                    : edit_box { key = "t94"; edit_width = 19; value = "0.25+0.25+0.25"; }
                    : text { label = "颜色号:"; width = 8; fixed_width = true; }
                    : edit_box { key = "c94"; edit_width = 4; value = "2"; }
                }
                : row {
                    : button { key = "b93"; label = "93"; width = 4; fixed_width = true; }
                    : text { label = "区层厚:"; width = 13; fixed_width = true; }
                    : edit_box { key = "t93"; edit_width = 19; value = "0.3"; }
                    : text { label = "颜色号:"; width = 8; fixed_width = true; }
                    : edit_box { key = "c93"; edit_width = 4; value = "3"; }
                }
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
                : text { label = "93区起始层:"; width = 16; fixed_width = true; }
                : edit_box { key = "t_start_layer"; edit_width = 10; value = "1"; }
            }
            : row {
                : text { label = "中线起始里程:"; width = 16; fixed_width = true; }
                : edit_box { key = "t_sta_start"; edit_width = 10; value = "0"; }
            }
            : row {
                : text { label = "坐标小数位数:"; width = 16; fixed_width = true; }
                : edit_box { key = "t_dec_coord"; edit_width = 10; value = "3"; }
            }
            : row {
                : text { label = "面积小数位数:"; width = 16; fixed_width = true; }
                : edit_box { key = "t_dec_area"; edit_width = 10; value = "3"; }
            }

            : row {
                : column {
                    : toggle { key = "cb_range"; label = "生成填筑范围线"; value = "0"; }
                    : toggle { key = "cb_coord"; label = "导出实地坐标"; value = "0"; }
                    : toggle { key = "cb_area";  label = "导出层面积"; value = "0"; }
                }
                : column {
                    : toggle { key = "cb_append"; label = "同名文件追加数据"; value = "0"; }
                    : toggle { key = "cb_midang"; label = "节点处角度居中"; value = "1"; }
                    : toggle { key = "cb_nozero"; label = "小数补零"; value = "1"; }
                }
            }
        }
    }

    : row {
        : button { key = "accept"; label = "确 定"; is_default = true; width = 14; }
        : button { key = "cancel"; label = "取 消"; is_cancel = true; width = 14; }
        : button { key = "btn_output"; label = "断面/输出设置..."; width = 20; }
        : button { key = "btn_help"; label = "帮助"; width = 10; }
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
        : text { label = "说明: 优先从断面上方文字识别 Kxxx+xxx，识别不到时按起始桩号+增量编号"; }
    }
    : boxed_column {
        label = " 【成果输出】 ";
        : row {
            : text { label = "输出目录:"; width = 14; fixed_width = true; }
            : edit_box { key = "t_outdir"; edit_width = 34; value = ""; }
            : button { key = "btn_browse"; label = "浏览..."; width = 12; }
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
            : toggle { key = "cb_export"; label = "导出成果表"; value = "1"; }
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
    : text { label = "【操作流程】(与 QTools 路基分层一致)"; }
    : text { label = "1. 输入 DM 或 LJFC 打开参数对话框"; }
    : text { label = "2. 设置 96/95/94/93 各区层厚组合与颜色号"; }
    : text { label = "3. 框选一个或多个路基横断面(区顶线多段线)"; }
    : text { label = "4. 自动分区分层、绘制分层线、标注并导出成果表"; }
    : text { label = ""; }
    : text { label = "【层厚组合写法】用 + 连接，如 0.2+0.2+0.2+0.2"; }
    : text { label = "【93区层厚】固定值重复铺设至地面线"; }
    : text { label = "【颜色号】AutoCAD 颜色索引 1红 2黄 3绿 4青 5蓝 6洋红 7白"; }
    : text { label = "【横纵比例】图面单位与实际单位换算，1000=图面mm转实际m"; }
    : text { label = "【93区起始层】93区底层层号，向上依次为94/95/96区"; }
    : ok_button { label = "关 闭"; width = 12; }
}
