----------------------------------------------------------------------
-- Lịch hoạt động (Alt+B) - đi kèm plugin Kéo xe (KTKeoXe).
-- Bảng: cấp, hoạt động, giờ, báo danh (đếm ngược), các thứ trong tuần (T2..CN), giờ vào, còn bao lâu.
-- Nhắc trước 5 phút.
-- Lịch chép từ server: Gamecenter\setting\scheduletask\tasklist.ini (giờ) và các script:
--   thứ trong tuần: Lãnh thổ domainbattle_def OPEN_DATE; Thi đấu môn phái / Loạn phái factionbattle_def
--     OPEN_WEEK_DATE (+ factionbattle_gs ChonCheDo); Kỳ Lân hoakylan_GC; Hoa Sơn luận kiếm ChuyenPKVLMC.
--   báo danh: Bạch Hổ ApplyStart :50 -> PKStart :00; Thi đấu môn phái SIGN_UP 30 phút; Công thành chiến
--     CTC_TIME_BD 15 phút (trận 45 phút); Lãnh thổ tuyên chiến 20:00 -> khai chiến 20:30;
--     Tống Kim TIMER_SIGNUP 6 giây (mở là vào, trận 30 phút).
--   cấp: Battle.LEVEL_LIMIT {50, 90} (Tống Kim, Bạch Hổ: sơ cấp 50-89, cao cấp 90+); factionbattle MIN_LEVEL 50;
--     xoyogame MIN_LEVEL 80; Tần Lăng 100; Đoán đèn 30; Hoa Sơn luận kiếm 30 (có phái).
-- Server đổi lịch thì sửa bảng HD bên dưới.
-- Tải lại: Ui:GetClass("KTLichHD"):Reload()
----------------------------------------------------------------------
local tbLich = Ui:GetClass("KTLichHD");

tbLich.BTN_CLOSE = "BtnClose";
tbLich.TXT_NOW   = "TxtNow";
tbLich.LST_HEAD  = "LstHead";
tbLich.LST_HD    = "LstHD";
tbLich.BTN_NHAC  = "BtnNhac";
tbLich.TXT_NOTE  = "TxtNote";
tbLich.CFG_FILE  = "\\user\\KTKeoXe\\lich_hd.dat";
tbLich.NHAC_PHUT = 5;      -- nhắc trước bao nhiêu phút
tbLich.NCOT      = 13;     -- Cấp, Hoạt động, Giờ, Báo danh, T2..CN, Giờ vào, Còn
tbLich.THU = { "T2", "T3", "T4", "T5", "T6", "T7", "CN" };
tbLich.THU_DAI = { "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy", "Chủ Nhật" };

local ALL = { 1, 1, 1, 1, 1, 1, 1 };
local function Thu(...)   -- Thu(2, 4, 7) -> T2, T4, T7 (8 = CN)
	local tb = { 0, 0, 0, 0, 0, 0, 0 };
	for _, n in ipairs({ ... }) do tb[n - 1] = 1; end
	return tb;
end

-- Tiêu Dao Cốc: đúng như tasklist.ini (15 phút một lần, server thiếu 14:45 và 23:45)
local tbXoyo = {};
for h = 0, 23 do
	for m = 0, 45, 15 do
		local n = h * 100 + m;
		if (n ~= 1445 and n ~= 2345) then table.insert(tbXoyo, n); end
	end
end

-- cap: cấp tham gia; ten; gio: chữ trên bảng; vao: giờ vào / bắt đầu (HHMM); thu: T2..CN;
-- bd: số phút báo danh trước giờ vào (nil = không báo danh, 0 = mở là vào); dai: số phút diễn ra (nếu biết);
-- nhac: có nhắc trước giờ không
tbLich.HD = {
	{ cap = "50+", ten = "Bạch Hổ Đường", gio = "Vào :00, BD :50",
		vao = { 0, 100, 200, 300, 400, 500, 600, 700, 900, 1000, 1100, 1200, 1300, 1400, 1500, 1600, 1700, 1800, 2200, 2300 },
		thu = ALL, bd = 10, dai = 30, nhac = true },
	{ cap = "50+", ten = "Tống Kim", gio = "0:50, 2:50 ... 22:50",
		vao = { 50, 250, 450, 650, 850, 1050, 1250, 1450, 1650, 1850, 2050, 2250 },
		thu = ALL, bd = 0, dai = 30, nhac = true },
	{ cap = "50+", ten = "Thi đấu môn phái", gio = "BD 19:30, vào 20:00", vao = { 2000 }, thu = Thu(3, 6), bd = 30, nhac = true },
	{ cap = "50+", ten = "Thi đấu Loạn phái", gio = "BD 19:30, vào 20:00", vao = { 2000 }, thu = Thu(5), bd = 30, nhac = true },
	{ cap = "30+", ten = "Hoa Sơn luận kiếm", gio = "19:00 - 20:00", vao = { 1900 }, thu = Thu(7), dai = 60, nhac = true },
	{ cap = "-", ten = "Kỳ Lân (Hỏa/Hắc/Lam)", gio = "19:15 - 22:00", vao = { 1915 }, thu = Thu(2, 4, 7), dai = 165, nhac = true },
	{ cap = "-", ten = "Quân Nguyên Mông", gio = "19:00 - 20:16", vao = { 1900 }, thu = ALL, dai = 76, nhac = true },
	{ cap = "Bang hội", ten = "Lãnh thổ chiến", gio = "Tuyên 20:00, đánh 20:30", vao = { 2030 }, thu = Thu(7, 8), bd = 30, nhac = true },
	{ cap = "Bang hội", ten = "Công thành chiến", gio = "BD 10:00, 16:00, 20:00", vao = { 1015, 1615, 2015 },
		thu = ALL, bd = 15, dai = 45, nhac = true },
	{ cap = "100+", ten = "Tần Lăng tầng 5", gio = "14:15, 16:00, 22:00", vao = { 1415, 1600, 2200 }, thu = ALL, dai = 90, nhac = true },
	{ cap = "30+", ten = "Đoán đèn", gio = "12:30", vao = { 1230 }, thu = ALL, nhac = true },
	{ cap = "80+", ten = "Tiêu Dao Cốc", gio = "15 phút một lượt", vao = tbXoyo, thu = ALL, nhac = false },
};

local function Now()
	return GetTime();
end

-- cột thứ (1 = T2 ... 7 = CN) của một thời điểm
local function Col(nTime)
	local t = os.date("*t", nTime);
	return (t.wday + 5) % 7 + 1, t;
end

-- 0 giờ của ngày chứa nTime
local function Midnight(nTime)
	local t = os.date("*t", nTime);
	return nTime - (t.hour * 3600 + t.min * 60 + t.sec);
end

-- Lần vào kế tiếp (hoặc đang diễn ra) của một hoạt động: nStart, bDangDien
function tbLich:Next(tbHD, nNow)
	local nDai = (tbHD.dai or 0) * 60;
	local nToday = Midnight(nNow);
	for d = -1, 7 do
		local nDay = Midnight(nToday + d * 86400 + 3 * 3600);   -- (+3 giờ: phòng lệch giờ khi cộng ngày)
		local nCol = Col(nDay + 3600);
		if (tbHD.thu[nCol] == 1) then
			for _, n in ipairs(tbHD.vao) do
				local nStart = nDay + math.floor(n / 100) * 3600 + (n % 100) * 60;
				if (nStart > nNow) then return nStart, false; end
				if (nDai > 0 and nNow < nStart + nDai) then return nStart, true; end
			end
		end
	end
	return nil;
end

local function HHMM(nTime) return os.date("%H:%M", nTime); end

local function ConLai(nSec)
	if (nSec < 60) then return "< 1 phút"; end
	local nPhut = math.floor(nSec / 60);
	if (nPhut < 60) then return nPhut .. " phút"; end
	local nGio = math.floor(nPhut / 60);
	if (nGio < 24) then return string.format("%dg%02d", nGio, nPhut % 60); end
	return math.floor(nGio / 24) .. " ngày " .. (nGio % 24) .. "g";
end

-- "21:50" nếu hôm nay, "T3 19:30" nếu ngày khác
function tbLich:Moc(nTime, nNow)
	if (Midnight(nTime) == Midnight(nNow)) then return HHMM(nTime); end
	return self.THU[Col(nTime)] .. " " .. HHMM(nTime);
end

-- Chữ cột "Báo danh": chưa tới giờ báo danh -> giờ + đếm ngược; đang báo danh -> đếm ngược tới giờ vào
function tbLich:BaoDanh(tbHD, nStart, bDang, nNow)
	if (not tbHD.bd) then return "-"; end
	if (not nStart) then return "-"; end
	if (tbHD.bd == 0) then
		return bDang and "Đang mở" or "Mở là vào";
	end
	if (bDang) then return "Đã đóng"; end
	local nBD = nStart - tbHD.bd * 60;
	if (nNow >= nBD) then
		return "Đang BD: " .. ConLai(nStart - nNow);   -- đang báo danh, còn bao lâu tới giờ vào
	end
	if (Midnight(nBD) == Midnight(nNow)) then
		return HHMM(nBD) .. " (" .. ConLai(nBD - nNow) .. ")";
	end
	return self:Moc(nBD, nNow);
end

local function Group() return tbLich.szGroup or Ui.UI_KTLICHHD; end

function tbLich:Visible()
	return Ui.UI_KTLICHHD and UiManager:WindowVisible(Ui.UI_KTLICHHD) == 1;
end

-- Dữ liệu cho bảng: danh sách dòng (13 cột) đã sắp theo lần tới
function tbLich:BuildRows(nNow)
	local nToday = Col(nNow);
	local tbRows = {};
	for i, tbHD in ipairs(self.HD) do
		local nStart, bDang = self:Next(tbHD, nNow);
		local tbRow = { tbHD.cap, tbHD.ten, tbHD.gio, self:BaoDanh(tbHD, nStart, bDang, nNow) };
		for c = 1, 7 do
			tbRow[4 + c] = (tbHD.thu[c] == 1) and ((c == nToday) and "[x]" or "x") or "";
		end
		if (nStart) then
			tbRow[12] = self:Moc(nStart, nNow);
			tbRow[13] = bDang and "Đang diễn ra" or ConLai(nStart - nNow);
		else
			tbRow[12], tbRow[13] = "-", "-";
		end
		-- sắp: đang diễn ra trước, rồi theo mốc gần nhất (báo danh hoặc vào)
		local nMoc = nStart and (nStart - (tbHD.bd or 0) * 60) or 1e12;
		tbRow.nSort = bDang and -1 or nMoc;
		tbRow.nIdx = i;
		table.insert(tbRows, tbRow);
	end
	table.sort(tbRows, function(a, b)
		if (a.nSort ~= b.nSort) then return a.nSort < b.nSort; end
		return a.nIdx < b.nIdx;
	end);
	return tbRows;
end

function tbLich:HeadRow(nNow)
	local nCol = Col(nNow);
	local tbHead = { "Cấp", "Hoạt động", "Giờ", "Báo danh" };
	for c = 1, 7 do tbHead[4 + c] = (c == nCol) and ("[" .. self.THU[c] .. "]") or self.THU[c]; end
	tbHead[12], tbHead[13] = "Giờ vào", "Còn";
	return tbHead;
end

function tbLich:Refresh()
	if (not self:Visible()) then return; end
	local szG = Group();
	local nNow = Now();
	local nCol = Col(nNow);
	TxtEx_SetText(szG, self.TXT_NOW, string.format("Hôm nay: <color=yellow>%s %s<color>, bây giờ <color=yellow>%s<color> (giờ server). Sắp theo mốc gần nhất.",
		self.THU_DAI[nCol], os.date("%d/%m/%Y", nNow), HHMM(nNow)));
	Lst_Clear(szG, self.LST_HEAD);
	for c, sz in ipairs(self:HeadRow(nNow)) do Lst_SetCell(szG, self.LST_HEAD, 1, c - 1, sz); end
	Lst_Clear(szG, self.LST_HD);
	for r, tbRow in ipairs(self:BuildRows(nNow)) do
		for c = 1, self.NCOT do Lst_SetCell(szG, self.LST_HD, r, c - 1, tbRow[c] or ""); end
	end
end

----------------------------------------------------------------------
-- Nhắc trước giờ (giờ báo danh nếu có, không thì giờ vào)
----------------------------------------------------------------------
function tbLich:LoadCfg()
	if (self.bLoaded) then return; end
	self.bLoaded = true;
	self.bNhac = 1;
	local szData = KFile.ReadTxtFile(self.CFG_FILE);
	if (szData and string.find(szData, "nhac=0")) then self.bNhac = 0; end
end

function tbLich:SaveCfg()
	KFile.WriteFile(self.CFG_FILE, "nhac=" .. tostring(self.bNhac) .. "\n");
end

function tbLich:CheckNhac()
	self:LoadCfg();
	if (self.bNhac ~= 1 or not me or not me.szName or me.szName == "") then return; end
	local nNow = Now();
	self.tbDaNhac = self.tbDaNhac or {};
	for i, tbHD in ipairs(self.HD) do
		if (tbHD.nhac) then
			local nStart, bDang = self:Next(tbHD, nNow);
			if (nStart and not bDang) then
				local nBD = nStart - (tbHD.bd or 0) * 60;
				local bCoBD = (tbHD.bd and tbHD.bd > 0);
				local nMoc = (bCoBD and nNow < nBD) and nBD or nStart;
				local nCon = nMoc - nNow;
				local szKey = i .. "_" .. nMoc;
				if (nCon <= self.NHAC_PHUT * 60 and not self.tbDaNhac[szKey]) then
					self.tbDaNhac[szKey] = true;
					local szMsg;
					if (nMoc == nBD and bCoBD) then
						szMsg = string.format("%s: báo danh lúc %s (còn %s), vào lúc %s", tbHD.ten, HHMM(nBD), ConLai(nCon), HHMM(nStart));
					else
						szMsg = string.format("%s: vào lúc %s (còn %s)", tbHD.ten, HHMM(nStart), ConLai(nCon));
					end
					me.Msg("<color=gold>[Lịch hoạt động]<color> <color=yellow>" .. szMsg .. "<color>");
					pcall(UiManager.OpenWindow, UiManager, "UI_INFOBOARD", "<bclr=pink><color=white>" .. szMsg .. "<color>");
				end
			end
		end
	end
end

function tbLich:StartTimer()
	if (self.nTimerId) then return; end
	self.nTimerId = Ui.tbLogic.tbTimer:Register(2 * Env.GAME_FPS, function()
		pcall(tbLich.CheckNhac, tbLich);
		if (tbLich:Visible()) then pcall(tbLich.Refresh, tbLich); end
	end);
end

----------------------------------------------------------------------
-- Cửa sổ
----------------------------------------------------------------------
function tbLich:OnOpen()
	local szG = rawget(self, "UIGROUP");
	if (szG) then tbLich.szGroup = szG; end
	tbLich:LoadCfg();
	Btn_Check(Group(), tbLich.BTN_NHAC, tbLich.bNhac);
	TxtEx_SetText(Group(), tbLich.TXT_NOTE,
		"<color=gray>[x] = có hôm nay. BD = báo danh; \"Đang BD: 7 phút\" = đang báo danh, 7 phút nữa vào. Tống Kim, Bạch Hổ: cấp 50-89 vào sơ cấp, 90+ vào cao cấp. " ..
		"Giờ chép từ lịch server; hoạt động liên server / sự kiện theo mùa không đưa vào.<color>");
	tbLich:StartTimer();
	tbLich:Refresh();
end

function tbLich:OnButtonClick(szWnd, nParam)
	if (szWnd == tbLich.BTN_CLOSE) then
		UiManager:CloseWindow(Ui.UI_KTLICHHD);
	elseif (szWnd == tbLich.BTN_NHAC) then
		tbLich.bNhac = (nParam == 1) and 1 or 0;
		tbLich:SaveCfg();
		me.Msg("<color=gold>[Lịch hoạt động]<color> Nhắc trước " .. tbLich.NHAC_PHUT .. " phút: " ..
			((tbLich.bNhac == 1) and "BẬT" or "TẮT"));
	end
end

function tbLich:Reload()
	local szFile = "\\interface\\KTKeoXe\\KTLichHD.lua";
	assert(loadstring(KFile.ReadTxtFile(szFile), szFile))();
	me.Msg("<color=gold>[Lịch hoạt động]<color> Đã tải lại script.");
end

if (not Ui.UI_KTLICHHD) then
	Ui:RegisterNewUiWindow("UI_KTLICHHD", "KTLichHD", {"a", 25, 60}, {"b", 140, 120}, {"c", 200, 140});
end

local tCmdLich = { "UiManager:SwitchWindow(Ui.UI_KTLICHHD)", "KTLichHD", "", "Alt+B" };
AddCommand(tCmdLich[4], tCmdLich[3], tCmdLich[2], UiShortcutAlias.emKSTATE_INGAME);
UiShortcutAlias:AddAlias(tCmdLich[2], tCmdLich[1]);

pcall(tbLich.StartTimer, tbLich);
