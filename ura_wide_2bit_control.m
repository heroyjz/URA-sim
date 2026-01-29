function ura_wide_2bit_control
    % ================= 配置区域 =================
    % 频率范围
    F_MIN = 0.5; F_MAX = 2.5;
    
    % 间距范围 (保持 100cm 上限)
    D_MIN_CM = 2.0; 
    D_MAX_CM = 100.0; 
    
    % dB 显示范围
    DB_MIN = -40; 
    DB_MAX = +15; 
    % ===========================================

    c = 3e8;

    % 1. 创建界面
    fig = uifigure('Name', '4元URA - 宽间距 + 2Bit波束控制', ...
        'Position', [100, 100, 1100, 700], 'Color', 'w');

    g = uigridlayout(fig, [2, 3]);
    g.RowHeight = {'1x', 200}; 
    g.ColumnWidth = {'1x', '1x', '1x'};

    %% 2. 绘图区
    % --- 左：阵列相位示意图 ---
    ax_geo = uiaxes(g);
    ax_geo.Layout.Row = 1;
    ax_geo.Layout.Column = 1;
    title(ax_geo, '天线相位分布 (Tx Phase)');
    axis(ax_geo, 'equal'); 
    grid(ax_geo, 'on'); hold(ax_geo, 'on');
    xlim(ax_geo, [-1.5 1.5]); ylim(ax_geo, [-1.5 1.5]);
    rectangle(ax_geo, 'Position', [-1.1 -1.1 2.2 2.2], 'Curvature', 0.1, 'LineStyle', '--');
    
    % --- 中：俯仰面 (侧视) ---
    ax_el = polaraxes(g);
    ax_el.Layout.Row = 1;
    ax_el.Layout.Column = 2;
    ax_el.ThetaZeroLocation = 'top'; 
    ax_el.ThetaDir = 'clockwise';
    title(ax_el, '侧视 (XZ切面)');
    subtitle(ax_el, 'XZ平面 (Elevation)');
    ax_el.RLim = [DB_MIN, DB_MAX];
    hold(ax_el, 'on');
    h_line_el = polarplot(ax_el, 0, 0, 'LineWidth', 1.5, 'Color', 'r'); 

    % --- 右：水平面 (俯视) ---
    ax_az = polaraxes(g);
    ax_az.Layout.Row = 1;
    ax_az.Layout.Column = 3;
    title(ax_az, '水平面 (XY切面)');
    subtitle(ax_az, 'XY平面 (Azimuth) - 核心观察区');
    ax_az.RLim = [DB_MIN, DB_MAX];
    h_line_az = polarplot(ax_az, 0, 0, 'LineWidth', 2.0, 'Color', 'b');

    %% 3. 控制面板
    pnl = uipanel(g);
    pnl.Layout.Row = 2;
    pnl.Layout.Column = [1, 3];
    pnl.Title = '控制台 (2-Bit 模式 + 宽间距)';
    pnl.FontSize = 14;
    pnl.BackgroundColor = [0.95 0.98 1.0]; % 稍微带点蓝，区分控制区

    % === A. 2-Bit 开关区域 ===
    % Bit 1
    uilabel(pnl, 'Position', [40, 130, 50, 30], 'Text', 'Bit 1:', 'FontSize', 16, 'FontWeight', 'bold');
    sw_b1 = uiswitch(pnl, 'slider', 'Position', [100, 135, 45, 20]);
    sw_b1.Items = {'0', '1'}; 
    
    % Bit 0
    uilabel(pnl, 'Position', [40, 90, 50, 30], 'Text', 'Bit 0:', 'FontSize', 16, 'FontWeight', 'bold');
    sw_b0 = uiswitch(pnl, 'slider', 'Position', [100, 95, 45, 20]);
    sw_b0.Items = {'0', '1'};

    % 模式显示
    lbl_mode_title = uilabel(pnl, 'Position', [180, 130, 300, 30], 'Text', '模式 00: Omni', 'FontSize', 16, 'FontColor', 'b', 'FontWeight', 'bold');
    txt_desc = uitextarea(pnl, 'Position', [180, 40, 280, 80], ...
        'Editable', 'off', 'FontSize', 12, 'BackgroundColor', [0.95 0.98 1.0]);

    % === B. 物理参数区域 ===
    % 间距
    uilabel(pnl, 'Position', [500, 130, 120, 20], 'Text', '物理间距 (cm):');
    sld_dist = uislider(pnl, 'Position', [630, 139, 300, 3]);
    sld_dist.Limits = [D_MIN_CM, D_MAX_CM]; 
    sld_dist.Value = 10.0;
    
    % 频率
    uilabel(pnl, 'Position', [500, 90, 120, 20], 'Text', '频率 (GHz):');
    sld_freq = uislider(pnl, 'Position', [630, 99, 300, 3]);
    sld_freq.Limits = [F_MIN, F_MAX]; 
    sld_freq.Value = 1.5;

    % 数值显示
    lbl_dist_val = uilabel(pnl, 'Position', [950, 130, 100, 20], 'Text', '10.0 cm');
    lbl_d_lambda = uilabel(pnl, 'Position', [630, 50, 300, 20], 'Text', 'd/λ: --');
    
    % 占位符
    h_phase_txt = [];

    %% 4. 回调绑定
    sw_b1.ValueChangedFcn = @(src, e) updateSim();
    sw_b0.ValueChangedFcn = @(src, e) updateSim();
    sld_dist.ValueChangingFcn = @(src, e) updateSim(e.Value, sld_freq.Value);
    sld_freq.ValueChangingFcn = @(src, e) updateSim(sld_dist.Value, e.Value);
    
    % 初始化
    updateSim(sld_dist.Value, sld_freq.Value);

    function updateSim(d_cm, f_ghz)
        if nargin < 2
            d_cm = sld_dist.Value;
            f_ghz = sld_freq.Value;
        end

        % --- 1. 计算物理参数 ---
        lambda_m = c / (f_ghz * 1e9);
        d_m = d_cm / 100;
        k = 2 * pi / lambda_m;
        
        lambda_cm = lambda_m * 100;
        d_lambda_ratio = d_cm / lambda_cm;

        % 更新UI数值
        lbl_dist_val.Text = sprintf('%.1f cm', d_cm);
        
        % 栅瓣警告逻辑
        if d_lambda_ratio > 1.0
            warn_txt = '(严重混叠)'; color = 'r';
        elseif d_lambda_ratio > 0.6
            warn_txt = '(有副瓣)'; color = [0.8 0.5 0];
        else
            warn_txt = '(干净)'; color = 'k';
        end
        lbl_d_lambda.Text = sprintf('d/\\lambda: %.2f %s', d_lambda_ratio, warn_txt);
        lbl_d_lambda.FontColor = color;

        % --- 2. 2-Bit 状态解析 ---
        bit1 = str2double(sw_b1.Value);
        bit0 = str2double(sw_b0.Value);
        state = bit1 * 2 + bit0;

        % --- 3. 确定相位矩阵 (核心逻辑) ---
        % 定义: TopLeft, TopRight; BottomLeft, BottomRight
        switch state
            case 0 % [0 0] -> 全向/螺旋
                % 目的：消除天顶，能量均匀挤向水平四周
                phases_deg = [90, 0; 180, 270]; 
                mode_title = '模式 00: Omni (Spiral)';
                mode_desc = '【全向模式】天顶零陷，水平面呈甜甜圈状。适合未知方向的广播。';
                
            case 1 % [0 1] -> X轴双向
                % 左右反相，前后同相
                phases_deg = [0, 180; 0, 180];
                mode_title = '模式 01: Bi-Dir X';
                mode_desc = '【左右夹击】能量集中在 0° 和 180°。适合覆盖左右两侧区域。';
                
            case 2 % [1 0] -> Y轴双向
                % 上下反相，左右同相
                phases_deg = [0, 0; 180, 180];
                mode_title = '模式 10: Bi-Dir Y';
                mode_desc = '【前后夹击】能量集中在 90° 和 270°。适合覆盖前后两侧区域。';
                
            case 3 % [1 1] -> 对角四叶草
                % 对角同相
                phases_deg = [0, 180; 180, 0];
                mode_title = '模式 11: Diagonal (Quad)';
                mode_desc = '【对角模式】能量分裂向四个角落 (45/135/225/315°)。补充覆盖盲区。';
        end
        
        lbl_mode_title.Text = mode_title;
        txt_desc.Value = mode_desc;

        % --- 4. 更新左图 (相位可视化) ---
        delete(h_phase_txt); h_phase_txt = [];
        coords = [-0.5 -0.5; 0.5 -0.5; -0.5 0.5; 0.5 0.5];
        % 映射: BL, BR, TL, TR (注意索引顺序)
        p_val = [phases_deg(2,1), phases_deg(2,2), phases_deg(1,1), phases_deg(1,2)];
        labels = {'BL', 'BR', 'TL', 'TR'};
        
        for i = 1:4
            t = text(ax_geo, coords(i,1), coords(i,2), ...
                sprintf('%s\n%d^o', labels{i}, p_val(i)), ...
                'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold');
            h_phase_txt = [h_phase_txt, t];
        end

        % --- 5. 计算辐射图 ---
        pos_x = [-d_m/2, d_m/2]; 
        pos_y = [-d_m/2, d_m/2];
        [X, Y] = meshgrid(pos_x, pos_y);
        % meshgrid Y 是从小到大 (-d/2 到 d/2)，对应矩阵行索引 1 到 2
        % phases_deg 行索引 1 是 Top, 2 是 Bottom
        % 所以需要上下翻转 phases 以匹配 Y 坐标的增长方向
        P_rad = deg2rad(flipud(phases_deg)); 
        
        x_vec = X(:); y_vec = Y(:); p_vec = P_rad(:);

        % (A) 俯仰面 (XZ切面)
        theta_scan = deg2rad(0:0.2:360); % 高分辨率
        phi_fix = 0;
        AF_el = zeros(size(theta_scan));
        for i = 1:4
            spatial = k * (x_vec(i)*sin(theta_scan).*cos(phi_fix) + ...
                           y_vec(i)*sin(theta_scan).*sin(phi_fix));
            AF_el = AF_el + exp(1j * (spatial + p_vec(i)));
        end
        AF_el_dB = 20*log10(abs(AF_el) + 1e-9);
        AF_el_dB(AF_el_dB < DB_MIN) = DB_MIN;
        h_line_el.ThetaData = theta_scan;
        h_line_el.RData = AF_el_dB;

        % (B) 水平面 (XY切面)
        phi_scan = deg2rad(0:0.2:360); % 高分辨率
        theta_fix = pi/2;
        AF_az = zeros(size(phi_scan));
        for i = 1:4
            spatial = k * (x_vec(i)*sin(theta_fix).*cos(phi_scan) + ...
                           y_vec(i)*sin(theta_fix).*sin(phi_scan));
            AF_az = AF_az + exp(1j * (spatial + p_vec(i)));
        end
        AF_az_dB = 20*log10(abs(AF_az) + 1e-9);
        AF_az_dB(AF_az_dB < DB_MIN) = DB_MIN;
        h_line_az.ThetaData = phi_scan;
        h_line_az.RData = AF_az_dB;
    end
end