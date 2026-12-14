----------------------------------------------------------------------
-- Kéo xe (KTKeoXe) - chạy trên các tài khoản đi theo.
-- Theo sau chủ party (hoặc một tên chỉ định), tự tìm đường sang bản đồ
-- của chủ party, rồi:
--   * chế độ "Đánh theo": bật auto đánh gốc của game khi ở gần chủ party,
--     không đuổi quái ra xa quá bán kính đánh;
--   * chế độ "Chỉ đi theo + buff": không đánh, chỉ đi theo.
-- Cả hai chế độ có thể tự dùng chiêu buff/hồi máu theo danh sách mã chiêu
-- (mặc định Nga My: 98).
-- Mở bảng: Alt+K. Tải lại: Ui:GetClass("KTKeoXe"):Reload()
----------------------------------------------------------------------

local tbXe = Ui:GetClass("KTKeoXe");

tbXe.BTN_CLOSE     = "BtnClose";
tbXe.TXT_INFO      = "TxtInfo";
tbXe.BTN_MODEFIGHT = "BtnEnAssist";   -- ô "Đánh theo đội trưởng" ở thẻ Đối thủ (nMode 1/2)
tbXe.EDT_FOLLOW    = "EdtFollow";
tbXe.EDT_FIGHT     = "EdtFight";
tbXe.BTN_BUFFON    = "BtnBuffOn";
tbXe.CMB_BUFF      = "CmbBuff";
tbXe.EDT_INTERVAL  = "EdtInterval";
tbXe.BTN_REVIVE    = "BtnRevive";
tbXe.BTN_STICK     = "BtnStick";
tbXe.BTN_AUTOSTART = "BtnAutoStart";
tbXe.BTN_SELFFIGHT = "BtnSelfFight";
tbXe.BTN_FOOTFIGHT = "BtnFootFight";
tbXe.BTN_REPAIR    = "BtnRepair";     -- tự sửa đồ bằng Kim Tê
-- Thẻ
tbXe.WND_XE        = "WndXe";
tbXe.BTN_TABXE     = "BtnTabXe";
tbXe.WND_ENEMY     = "WndEnemy";
tbXe.BTN_TABENEMY  = "BtnTabEnemy";
tbXe.TXT_ENEMYHINT = "TxtEnemyHint";
tbXe.WND_SKILL     = "WndSkill";
tbXe.BTN_TABSKILL  = "BtnTabSkill";
-- Thẻ Kỹ năng (chiêu cho "Đánh theo khoảng cách")
tbXe.CMB_SKILL      = "CmbSkill";
tbXe.EDT_SKILLRANGE = "EdtSkillRange";
tbXe.BTN_SKILLADD   = "BtnSkillAdd";
tbXe.LST_SKILL      = "LstSkill";
tbXe.BTN_SKILLUP    = "BtnSkillUp";
tbXe.BTN_SKILLDOWN  = "BtnSkillDown";
tbXe.BTN_SKILLDEL   = "BtnSkillDel";
tbXe.TXT_SKILLHINT  = "TxtSkillHint";
-- Thẻ Đối thủ: { tên nút, trường cài đặt, thông báo bật, thông báo tắt }
-- (ô "Đánh theo đội trưởng" = BTN_MODEFIGHT, lưu ở nMode, xử lý riêng trong OnButtonClick)
tbXe.ENEMY_BTNS = {
	{ "BtnEnPlayer",    "bEnPlayer",
		"Ưu tiên người chơi: thấy người chơi đánh được là đánh trước quái.",
		"Không ưu tiên người chơi: người chơi và quái chọn theo khoảng cách." },
	{ "BtnEnNoReflect", "bEnNoReflect",
		"Bỏ quái phản đòn: không đánh quái đang bật phản đòn.",
		"Không bỏ quái phản đòn." },
	{ "BtnEnNoNormal",  "bEnNoNormal",
		"Bỏ quái thường: chỉ đánh tinh anh, thủ lĩnh và người chơi.",
		"Không bỏ quái thường." },
};
tbXe.DEFAULT_RANGE  = 520;
tbXe.BTN_ONOFF     = "BtnOnOff";   -- Bật / Tắt Kéo xe (thay cho dòng trạng thái cũ)
tbXe.TXT_TEAMLIST  = "TxtTeamList";
tbXe.BTN_SAVETEAM  = "BtnSaveTeam";
tbXe.BTN_QUICKTEAM = "BtnQuickTeam";
tbXe.BTN_CLEARTEAM = "BtnClearTeam";
tbXe.BTN_AUTOACCEPT = "BtnAutoAccept";

-- Đội đã lưu: một file dùng chung cho mọi cửa sổ game trên máy
tbXe.TEAM_FILE     = "\\user\\KTKeoXe\\doi_luu.dat";
tbXe.MAX_MEMBER    = 5;     -- tối đa 1 chủ party + 5 thành viên
tbXe.INVITE_GAP    = 0.6;   -- giây giữa hai lời mời

tbXe.TICK      = 0.25;    -- giây giữa hai lần xử lý
tbXe.SAVE_DIR  = "\\user\\KTKeoXe\\";
tbXe.FACTION_NGAMY = 5;

tbXe.bRunning   = tbXe.bRunning or 0;
tbXe.nLastPath  = 0;
tbXe.nLastGoto  = 0;
tbXe.nLastBuff  = 0;
tbXe.nBuffIdx   = 0;
tbXe.tbLastPos  = tbXe.tbLastPos or nil;   -- vị trí cuối cùng thấy chủ party {nMap, nX, nY}

----------------------------------------------------------------------
-- Tiện ích
----------------------------------------------------------------------
-- Thời gian tính bằng giây có phần lẻ (GetTime chỉ có giây chẵn)
local function NowSec()
	if (GetFrame) then
		return GetFrame() / Env.GAME_FPS;
	end
	return GetTime();
end

local function Clamp(n, nMin, nMax, nDefault)
	n = tonumber(n);
	if (not n) then return nDefault; end
	if (n < nMin) then return nMin; end
	if (n > nMax) then return nMax; end
	return n;
end

local function MapName(nMapId)
	local szName = nMapId and GetMapNameFormId(nMapId);
	if (not szName or szName == "") then
		szName = "Map " .. tostring(nMapId);
	end
	return szName;
end

local function ParseSkills(szText)
	local tb = {};
	for szId in string.gmatch(szText or "", "%d+") do
		local nId = tonumber(szId);
		if (nId and nId > 0) then
			table.insert(tb, nId);
		end
	end
	return tb;
end

function tbXe:Info(szMsg)
	me.Msg("<color=gold>[Kéo xe]<color> " .. szMsg);
	self:Log("CHAT " .. szMsg);
end

-- Nhật ký để kiểm tra trong game thật: \user\KTKeoXe\nhat_ky_<tên nhân vật>.txt
-- (giữ LOG_MAX dòng gần nhất, ghi ra file tối đa mỗi giây 1 lần)
tbXe.LOG_MAX = 1500;
function tbXe:Log(sz)
	local bOk = pcall(function()
		self.tbLog = self.tbLog or {};
		local nFrame = GetFrame and GetFrame() or 0;
		local nMana = me.nCurMana or -1;
		local szTime = "";
		if (os and os.date) then szTime = os.date("%H:%M:%S"); end
		table.insert(self.tbLog, string.format("%s f%d mp%d %s", szTime, nFrame, nMana, sz));
		while (#self.tbLog > self.LOG_MAX) do table.remove(self.tbLog, 1); end
		local nNow = nFrame / Env.GAME_FPS;
		self.bLogDirty = true;
		if (nNow - (self.nLogFlush or -100) >= 1) then
			self:FlushLog();
		end
	end);
	return bOk;
end

-- Ghi dòng còn trong bộ đệm ra file (bộ canh gọi đều đặn, để dòng cuối không bị kẹt lại)
function tbXe:FlushLog()
	if (not self.bLogDirty or not self.tbLog) then return; end
	self.bLogDirty = false;
	self.nLogFlush = (GetFrame and GetFrame() or 0) / Env.GAME_FPS;
	KFile.WriteFile("\\user\\KTKeoXe\\nhat_ky_" .. (me.szName or "") .. ".txt", table.concat(self.tbLog, "\n") .. "\n");
end

-- Ghi lý do đứng yên / trạng thái khi nó đổi (không ghi lặp lại)
function tbXe:LogState(sz)
	if (self.szLogState ~= sz) then
		self.szLogState = sz;
		self:Log("TRANG THAI " .. sz);
	end
end

function tbXe:Visible()
	return Ui.UI_KTKEOXE and UiManager:WindowVisible(Ui.UI_KTKEOXE) == 1;
end

function tbXe:SetStatus(szText, szInfo)
	if (szText ~= self.szStatus) then self:Log("KEO XE " .. tostring(szText)); end
	self.szStatus = szText;
	if (szInfo) then
		self.szInfo = szInfo;
	end
	if (self:Visible()) then
		-- (không còn dòng trạng thái "Đang chạy / Đang dừng" trên bảng; szStatus vẫn giữ để ghi nhật ký)
		if (szInfo) then
			TxtEx_SetText(self.UIGROUP, self.TXT_INFO, szInfo);
		end
	end
end

function tbXe:FightOn()
	if (self.tbRepair) then return; end   -- đang sửa đồ bằng Kim Tê: chờ sửa xong mới bật lại
	if (me.nAutoFightState ~= 1 and me.nFightState == 1 and me.IsDead() == 0) then
		self.bHeadHidden = nil;
		self.nQuietUntil = NowSec() + 1.5;   -- bật do plugin: không in "Tự động đánh" ra kênh chat
		AutoAi:UpdateCfg(Ui.tbLogic.tbAutoFightData:ShortKey());
	end
end

-- Chữ "Tự động đánh" trên đầu là hiệu ứng AutoAi.HEAD_STATE_SKILLID game gắn khi bật Ctrl+F
-- (auto_fight.lua AI_InitAttack). Ctrl+F do Kéo xe bật thì gỡ đi; chỉ là hình hiển thị, AI vẫn chạy.
tbXe.HEAD_SKILL_DEFAULT = 94;
function tbXe:HideFightHead()
	if (me.nAutoFightState ~= 1 or self.bHeadHidden) then return; end
	local nId = tonumber(AutoAi.HEAD_STATE_SKILLID) or self.HEAD_SKILL_DEFAULT;
	local bOk = pcall(me.RemoveSkillEffect, nId);
	self.bHeadHidden = true;
	self:Log("CTRL+F bat boi keo xe -> go chu tren dau (hieu ung " .. nId .. ", ok=" .. tostring(bOk) .. ")");
end

-- Game gắn chữ trên đầu + in "Tự động đánh" / "Ngừng tự đánh" mỗi lần bật / tắt Ctrl+F (auto_fight.lua
-- AI_InitAttack). Móc AI_InitAttack lúc chạy (không sửa file gốc): Ctrl+F do plugin bật / tắt thì làm đúng
-- các bước của AI_InitAttack trừ phần in chữ / gắn chữ trên đầu (game không cho thay me.Msg).
function tbXe:HookInitAttack()
	if (type(AutoAi.AI_InitAttack) ~= "function" or AutoAi.AI_InitAttack == self.fnMyInitAttack) then return; end
	self.fnOrigInitAttack = AutoAi.AI_InitAttack;
	self.fnMyInitAttack = function(tbAi, nAttack, ...)
		tbXe.bHeadHidden = nil;
		if (tbXe:IsQuietFight()) then
			local bOk, szErr = pcall(tbXe.InitAttackQuiet, tbXe, tbAi, nAttack);
			if (not tbXe.bQuietLogged or not bOk) then
				tbXe.bQuietLogged = true;
				tbXe:Log("CTRL+F khoi dong khong thong bao (bat=" .. tostring(nAttack) .. "): "
					.. (bOk and "duoc" or ("LOI " .. tostring(szErr) .. " -> dung ham goc")));
			end
			if (bOk) then
				if (nAttack == 1) then tbXe.bHeadHidden = true; end
				return;
			end
		end
		return tbXe.fnOrigInitAttack(tbAi, nAttack, ...);
	end
	AutoAi.AI_InitAttack = self.fnMyInitAttack;
end

-- Đúng như AutoAi:AI_InitAttack của game, bỏ: Log:Ui_SendLog, me.AddSkillEffect (chữ trên đầu), me.Msg
function tbXe:InitAttackQuiet(tbAi, nAttack)
	for _, sz in ipairs({ "nSec0", "nSec1", "nSec2", "nSec3", "nSec4", "nSec5", "nSec6", "nYe1", "nYe2", "nYe3",
		"nYe4", "nYe5", "nYe6", "nX1", "nY1", "TimeLost", "IsRead", "BookNum", "read_now", "Move_Time" }) do
		tbAi[sz] = 0;
	end
	AutoAi:BookInfo();
	AutoAi.LockAi(0);
	local nHead = tonumber(tbAi.HEAD_STATE_SKILLID) or self.HEAD_SKILL_DEFAULT;
	if (nAttack == 1) then
		tbAi.ncurmana = tbAi.ncurmana or me.nCurMana;   -- ChangeSkill so sánh với giá trị này
		tbAi:ChangeSkill();
		if (nTargetIndex == 1) then   -- (biến toàn cục như trong bản gốc)
			AutoAi.LockAi(nTargetIndex);
		else
			tbAi:InitKeepRange();
		end
		pcall(me.RemoveSkillEffect, nHead);
		local tbSkillInfo = KFightSkill.GetSkillInfo(me.nLeftSkill, 1);
		if (tbSkillInfo and tbSkillInfo.nHorseLimited == 1 and me.GetNpc().nIsRideHorse == 1) then
			Switch("horse");
		end
	else
		me.RemoveSkillEffect(nHead);
	end
	AutoAi.ProcessHandCommand("auto_pick", nAttack);
	AutoAi.ProcessHandCommand("auto_drug", nAttack);
end

-- Ctrl+F đang do plugin bật / tắt (kéo xe, hoặc vừa gọi FightOn / FightOff)?
-- Người chơi tự bấm Ctrl+F khi không kéo xe thì game vẫn báo như cũ.
function tbXe:IsQuietFight()
	if (NowSec() < (self.nQuietUntil or 0)) then return true; end   -- vừa do plugin bật / tắt
	if (self.bOn == 0) then return false; end
	return self.bRunning == 1 or self.bSelfCtrlF == true;
end

function tbXe:FightOff()
	if (me.nAutoFightState == 1) then
		self.nQuietUntil = NowSec() + 1.5;   -- tắt do plugin: không in "Ngừng tự đánh"
		AutoAi.ProcessHandCommand("auto_fight", 0);
	end
	AutoAi.SetTargetIndex(0);
end

----------------------------------------------------------------------
-- Cấu hình theo nhân vật
----------------------------------------------------------------------
function tbXe:Defaults()
	local bNgaMy = (me.nFaction == self.FACTION_NGAMY);
	local szSkills = "";
	if (bNgaMy) then
		szSkills = "98";
	elseif (AutoAi.ASSIST_SKILL_LIST and AutoAi.ASSIST_SKILL_LIST[me.nFaction]) then
		szSkills = table.concat(AutoAi.ASSIST_SKILL_LIST[me.nFaction], ",");
	end
	self.szLeader   = "";
	self.nMode      = bNgaMy and 2 or 1;   -- 1 = đánh theo, 2 = chỉ đi theo + buff
	self.nFollow    = 250;
	self.nFight     = 700;
	self.bBuff      = (szSkills ~= "") and 1 or 0;
	self.szSkills   = szSkills;
	self.nInterval  = 3;
	self.bRevive    = 1;
	self.bStick     = 1;
	self.bAutoStart  = 1;   -- vào tổ đội là tự theo sau
	self.bOn         = 1;   -- công tắc chung: 0 = tắt toàn bộ Kéo xe (Alt+K) trên nhân vật này
	self.bAutoAccept = 0;   -- tự nhận lời mời của chủ party: mỗi tài khoản tự bật
	self.bUseQKF     = 1;   -- dùng Càn khôn phù bay tới cạnh chủ party
	self.bUseTTP     = 1;   -- dùng Truyền tống phù vô hạn rút ngắn đường
	self.bSelfFight  = 0;   -- tài khoản chính: "Đánh theo khoảng cách" (chiêu ở thẻ Kỹ năng)
	self.bFootFight  = 0;   -- 1 = xuống ngựa rồi đánh, 0 = đánh trên ngựa
	self.bRepair     = 1;   -- tự sửa đồ bằng Kim Tê khi độ bền thấp
	self.tbSkillList = {};  -- thẻ Kỹ năng: { {nId, nRange}, ... } cho "Đánh theo khoảng cách" (không dùng Ctrl+F)
	-- thẻ Đối thủ (như tab Enemy của Auto PK Pro). Ưu tiên: đánh theo đội trưởng > ưu tiên người chơi
	-- > bỏ quái phản đòn > bỏ quái thường
	self.bEnPlayer    = 1;  -- ưu tiên người chơi
	self.bEnNoReflect = 1;  -- bỏ quái phản đòn
	self.bEnNoNormal  = 0;  -- bỏ quái thường (chỉ đánh tinh anh / thủ lĩnh / người chơi)
end

function tbXe:FilePath()
	return self.SAVE_DIR .. me.szName .. ".dat";
end

function tbXe:Save()
	local tbData = {
		szLeader = self.szLeader, nMode = self.nMode, nFollow = self.nFollow,
		nFight = self.nFight, bBuff = self.bBuff, szSkills = self.szSkills,
		nInterval = self.nInterval, bRevive = self.bRevive, bStick = self.bStick,
		bOn = self.bOn, bAutoStart = self.bAutoStart, bAutoAccept = self.bAutoAccept,
		bUseQKF = self.bUseQKF, bUseTTP = self.bUseTTP,
		bSelfFight = self.bSelfFight, bFootFight = self.bFootFight,
		bRepair = self.bRepair, tbSkillList = self.tbSkillList,
		bEnPlayer = self.bEnPlayer,
		bEnNoReflect = self.bEnNoReflect, bEnNoNormal = self.bEnNoNormal,
	};
	local szData = Lib:Val2Str(tbData);
	KFile.WriteFile(self:FilePath(), szData);
	tbXe.szFileData = KFile.ReadTxtFile(self:FilePath()) or szData;
end

-- Vòng đánh tự nạp lại khi file cấu hình của nhân vật đổi (vd. bảng Alt+K lưu từ chỗ khác)
tbXe.CFG_CHECK = 3;   -- giây
function tbXe:CheckCfgFile()
	local nNow = GetFrame and (GetFrame() / Env.GAME_FPS) or GetTime();
	if (nNow - (self.nCfgCheck or -100) < self.CFG_CHECK) then return; end
	self.nCfgCheck = nNow;
	local szData = KFile.ReadTxtFile(self:FilePath());
	if (szData and self.szFileData and szData ~= self.szFileData) then
		self:Log("NAP LAI cau hinh vi file da doi");
		local szTab, nSel = self.szTab, self.nSkillSel;
		self:Load();
		self.szTab, self.nSkillSel = szTab, nSel;
		self:ResetRotation();
	end
end

function tbXe:Load()
	self:Defaults();
	self.szLoadedFor = me.szName;
	local szData = KFile.ReadTxtFile(self:FilePath());
	tbXe.szFileData = szData;
	if (not szData) then return; end
	local tbData = Lib:Str2Val(szData);
	if (type(tbData) ~= "table") then return; end
	-- (szLeader không còn: luôn theo chủ party; Càn khôn phù / Truyền tống phù luôn dùng khi theo sau
	--  -> bỏ qua các giá trị này nếu bản cũ đã lưu)
	for _, szKey in ipairs({ "nMode", "nFollow", "nFight", "bBuff", "szSkills", "nInterval", "bRevive", "bStick", "bAutoStart", "bAutoAccept", "bSelfFight", "bFootFight", "bRepair",
		"bEnPlayer", "bEnNoReflect", "bEnNoNormal", "bOn" }) do
		if (tbData[szKey] ~= nil) then
			self[szKey] = tbData[szKey];
		end
	end
	self.szLeader = "";
	self.bUseQKF, self.bUseTTP = 1, 1;
	-- (bManual của bản cũ: bỏ qua, nhân vật theo sau luôn đánh bằng Ctrl+F)
	if (type(tbData.tbSkillList) == "table") then
		self.tbSkillList = {};
		for _, t in ipairs(tbData.tbSkillList) do
			if (type(t) == "table" and tonumber(t[1])) then
				table.insert(self.tbSkillList, { tonumber(t[1]), tonumber(t[2]) or self.DEFAULT_RANGE });
			end
		end
	end
end

function tbXe:EnsureLoaded()
	if (self.szLoadedFor ~= me.szName) then
		self:Load();
	end
end

function tbXe:ReadForm()
	self.nFollow   = Clamp(Edt_GetInt(self.UIGROUP, self.EDT_FOLLOW), 100, 1500, 250);
	self.nFight    = Clamp(Edt_GetInt(self.UIGROUP, self.EDT_FIGHT), 200, 2000, 700);
	self.nInterval = Clamp(Edt_GetInt(self.UIGROUP, self.EDT_INTERVAL), 1, 600, 3);
	if (self.nFight < self.nFollow) then
		self.nFight = self.nFollow;
	end
	self:FillForm();
end

function tbXe:FillForm()
	Edt_SetInt(self.UIGROUP, self.EDT_FOLLOW, self.nFollow);
	Edt_SetInt(self.UIGROUP, self.EDT_FIGHT, self.nFight);
	self:FillBuffCombo();
	Edt_SetInt(self.UIGROUP, self.EDT_INTERVAL, self.nInterval);
	Btn_Check(self.UIGROUP, self.BTN_MODEFIGHT, (self.nMode == 1) and 1 or 0);
	Btn_Check(self.UIGROUP, self.BTN_BUFFON, self.bBuff);
	Btn_Check(self.UIGROUP, self.BTN_REVIVE, self.bRevive);
	Btn_Check(self.UIGROUP, self.BTN_STICK, self.bStick);
	Btn_Check(self.UIGROUP, self.BTN_AUTOSTART, self.bAutoStart);
	Btn_Check(self.UIGROUP, self.BTN_AUTOACCEPT, self.bAutoAccept);
	Btn_Check(self.UIGROUP, self.BTN_SELFFIGHT, self.bSelfFight);
	Btn_Check(self.UIGROUP, self.BTN_FOOTFIGHT, self.bFootFight);
	Btn_Check(self.UIGROUP, self.BTN_REPAIR, self.bRepair);
	Btn_Check(self.UIGROUP, self.BTN_ONOFF, (self.bOn ~= 0) and 1 or 0);
	for _, tb in ipairs(self.ENEMY_BTNS) do
		Btn_Check(self.UIGROUP, tb[1], self[tb[2]] or 0);
	end
end

-- Không còn nút Bắt đầu: các ô nhập luôn sửa được, đóng bảng là lưu
function tbXe:RefreshControls()
	for _, szWnd in ipairs({ self.EDT_FOLLOW, self.EDT_FIGHT, self.EDT_INTERVAL }) do
		Wnd_SetEnable(self.UIGROUP, szWnd, 1);
	end
end

----------------------------------------------------------------------
-- Đội đã lưu (dùng chung): { szLeader = "...", tbMembers = {"...", ...} }
-- (ô tự nhận lời mời nằm trong cấu hình riêng từng nhân vật, không ở đây)
----------------------------------------------------------------------
function tbXe:LoadTeam()
	local tbTeam = { szLeader = "", tbMembers = {} };
	local szData = KFile.ReadTxtFile(self.TEAM_FILE);
	if (szData) then
		local tbData = Lib:Str2Val(szData);
		if (type(tbData) == "table") then
			if (type(tbData.szLeader) == "string") then tbTeam.szLeader = tbData.szLeader; end
			if (type(tbData.tbMembers) == "table") then tbTeam.tbMembers = tbData.tbMembers; end
		end
	end
	return tbTeam;
end

-- Người mà tài khoản này nhận lời mời: tên ở ô "Theo tên", nếu trống thì chủ party đã lưu
function tbXe:ExpectedInviter()
	local szWant = string.gsub(self.szLeader or "", "^%s*(.-)%s*$", "%1");
	if (szWant ~= "") then
		return szWant;
	end
	local szSaved = self:LoadTeam().szLeader;
	if (szSaved ~= "" and szSaved ~= me.szName) then
		return szSaved;
	end
	return nil;
end

function tbXe:SaveTeam(tbTeam)
	KFile.WriteFile(self.TEAM_FILE, Lib:Val2Str(tbTeam));
end

-- Tên các thành viên đang ở trong tổ đội hiện tại (kể cả mình) -> {tên = true}
function tbXe:CurrentTeamNames()
	local tbNames = {};
	local _, tbList = me.GetTeamInfo();
	if (tbList) then
		for _, tbM in ipairs(tbList) do
			if (tbM.szName) then tbNames[tbM.szName] = true; end
		end
	end
	return tbNames, tbList;
end

function tbXe:SaveCurrentTeam()
	local tbNames, tbList = self:CurrentTeamNames();
	if (not tbList or #tbList < 2) then
		self:Info("Cần đang ở trong tổ đội có từ 2 người trở lên để lưu.");
		return;
	end
	local tbTeam = self:LoadTeam();
	tbTeam.szLeader = tbList[1].szName;
	tbTeam.tbMembers = {};
	for i = 2, #tbList do
		if (tbList[i].szName and #tbTeam.tbMembers < self.MAX_MEMBER) then
			table.insert(tbTeam.tbMembers, tbList[i].szName);
		end
	end
	self:SaveTeam(tbTeam);
	self:Info(string.format("Đã lưu đội: chủ party %s, %d thành viên.", tbTeam.szLeader, #tbTeam.tbMembers));
	self:RefreshTeamList();
end

function tbXe:ClearSavedTeam()
	local tbTeam = self:LoadTeam();
	tbTeam.szLeader = "";
	tbTeam.tbMembers = {};
	self:SaveTeam(tbTeam);
	self:Info("Đã xoá đội đã lưu.");
	self:RefreshTeamList();
end

-- bForce = true khi gọi từ OnOpen (lúc đó cửa sổ có thể chưa được tính là đang hiện)
function tbXe:RefreshTeamList(bForce)
	if (not bForce and not self:Visible()) then return; end
	local tbTeam = self:LoadTeam();
	local tbIn = self:CurrentTeamNames();
	local szText;
	if (tbTeam.szLeader == "") then
		szText = "<color=gray>Chưa lưu đội. Lập tổ đội như bình thường rồi bấm \"Lưu đội\" " ..
			"(ở bất kỳ cửa sổ nào trong đội).<color>";
	else
		local function Line(szRole, szName)
			local szMark = tbIn[szName] and "<color=green>trong đội<color>" or "<color=gray>chưa vào<color>";
			local szMe = (szName == me.szName) and " <color=yellow>(bạn)<color>" or "";
			return string.format("%s <color=white>%s<color>%s - %s\n", szRole, szName, szMe, szMark);
		end
		szText = Line("<color=gold>Chủ:<color>", tbTeam.szLeader);
		for i, szName in ipairs(tbTeam.tbMembers) do
			szText = szText .. Line(i .. ".", szName);
		end
	end
	self:EnsureLoaded();
	local szWho = self:ExpectedInviter();
	if (self.bAutoAccept == 1) then
		szText = szText .. "\nTài khoản này tự nhận lời mời: <color=green>BẬT<color>" ..
			(szWho and (" (của " .. szWho .. ")") or " <color=gray>(chưa có chủ party để nhận)<color>");
	else
		szText = szText .. "\nTài khoản này tự nhận lời mời: <color=red>TẮT<color>";
	end
	TxtEx_SetText(self.UIGROUP, self.TXT_TEAMLIST, szText);
	Btn_Check(self.UIGROUP, self.BTN_AUTOACCEPT, self.bAutoAccept);
end

-- Bấm ở cửa sổ chủ party: tạo đội (nếu chưa có) rồi mời lần lượt các thành viên đã lưu
function tbXe:QuickTeam()
	local tbTeam = self:LoadTeam();
	if (tbTeam.szLeader == "" or #tbTeam.tbMembers == 0) then
		self:Info("Chưa có đội đã lưu. Lập tổ đội rồi bấm \"Lưu đội\" trước.");
		return;
	end
	if (tbTeam.szLeader ~= me.szName) then
		self:Info("Hãy bấm Tổ đội nhanh ở cửa sổ của chủ party (" .. tbTeam.szLeader .. ").");
		return;
	end
	local tbIn, tbList = self:CurrentTeamNames();
	local tbInvite = {};
	for _, szName in ipairs(tbTeam.tbMembers) do
		if (not tbIn[szName]) then table.insert(tbInvite, szName); end
	end
	if (#tbInvite == 0) then
		self:Info("Tất cả thành viên đã ở trong đội.");
		return;
	end
	local bNeedCreate = (not tbList or #tbList == 0);
	if (bNeedCreate) then
		me.CreateTeam();
	end
	self:Info(string.format("Đang mời %d thành viên...", #tbInvite));
	local nIdx = 0;
	local function fnInvite()
		nIdx = nIdx + 1;
		local szName = tbInvite[nIdx];
		if (not szName) then
			tbXe:RefreshTeamList();
			return 0;
		end
		me.TeamInvite(0, szName);
		return;
	end
	-- đợi đội được tạo xong (nếu vừa tạo) rồi mời từng người
	local nFirst = bNeedCreate and (1.5 * Env.GAME_FPS) or 1;
	local function fnStart()
		Ui.tbLogic.tbTimer:Register(self.INVITE_GAP * Env.GAME_FPS, fnInvite);
		fnInvite();
		return 0;
	end
	Ui.tbLogic.tbTimer:Register(nFirst, fnStart);
end

-- Tự nhận lời mời tổ đội (cài riêng từng tài khoản, hoạt động kể cả khi chưa theo sau).
-- Chỉ nhận lời mời của: tên ở ô "Theo tên", hoặc (nếu trống) chủ party đã lưu.
function tbXe:ShouldAutoAccept(szPlayer)
	self:EnsureLoaded();
	local szWho = self:ExpectedInviter();
	if (not szWho or szPlayer ~= szWho) then
		return false;
	end
	if (self.bAutoAccept ~= 1) then
		me.Msg("<color=gold>[Kéo xe]<color> Có lời mời của " .. szPlayer ..
			" nhưng tài khoản này đang TẮT \"Tự nhận lời mời\" (bảng Alt+K).");
		return false;
	end
	return true;
end

function tbXe:HookInvite()
	local tbConfirm = Ui.tbLogic and Ui.tbLogic.tbConfirm;
	if (not tbConfirm or type(tbConfirm.OnTeamReceiveInvite) ~= "function") then return; end
	if (tbConfirm.OnTeamReceiveInvite == self.fnInviteHook) then return; end
	local fnOld = tbConfirm.OnTeamReceiveInvite;
	self.fnInviteHook = function(this, szKey, szPlayer, nPlayerId)
		local bOk, bAccept = pcall(tbXe.ShouldAutoAccept, tbXe, szPlayer);
		if (bOk and bAccept and tbXe:IsOn()) then
			me.TeamReplyInvite(1, nPlayerId, szPlayer);
			me.Msg("<color=gold>[Kéo xe]<color> Tự nhận lời mời tổ đội của " .. szPlayer);
			return;
		end
		return fnOld(this, szKey, szPlayer, nPlayerId);
	end
	tbConfirm.OnTeamReceiveInvite = self.fnInviteHook;
end

----------------------------------------------------------------------
-- Thẻ: "Kéo xe" / "Kỹ năng" / "Đối thủ"
----------------------------------------------------------------------
function tbXe:ShowTab(szTab)
	self.szTab = szTab;
	if (szTab ~= "skill" and szTab ~= "enemy") then szTab = "xe"; self.szTab = szTab; end
	Wnd_Hide(self.UIGROUP, self.WND_XE);
	Wnd_Hide(self.UIGROUP, self.WND_SKILL);
	Wnd_Hide(self.UIGROUP, self.WND_ENEMY);
	if (szTab == "skill") then
		Wnd_Show(self.UIGROUP, self.WND_SKILL);
		self:FillSkillCombo();
		self:RefreshSkillList();
	elseif (szTab == "enemy") then
		Wnd_Show(self.UIGROUP, self.WND_ENEMY);
		TxtEx_SetText(self.UIGROUP, self.TXT_ENEMYHINT,
			"<color=gray>Cài riêng cho từng nhân vật. Bỏ tích \"Đánh theo đội trưởng\": khi kéo xe chỉ đi theo " ..
			"(+ buff), không đánh. Tích: tới chỗ đội trưởng thì bật Ctrl+F của game để đánh, đi theo thì tắt " ..
			"(Ctrl+F tự chọn mục tiêu). Ba ô dưới dùng để chọn mục tiêu cho \"Đánh theo khoảng cách\" " ..
			"(không dùng Ctrl+F) và để xét có quái quanh đội trưởng khi tích \"Đánh dưới ngựa\". " ..
			"Đội trưởng cũng phải chạy Kéo xe trên cùng máy.<color>");
	else
		Wnd_Show(self.UIGROUP, self.WND_XE);
	end
	Btn_Check(self.UIGROUP, self.BTN_TABXE, (szTab == "xe") and 1 or 0);
	Btn_Check(self.UIGROUP, self.BTN_TABSKILL, (szTab == "skill") and 1 or 0);
	Btn_Check(self.UIGROUP, self.BTN_TABENEMY, (szTab == "enemy") and 1 or 0);
end

local function SkillName(nId)
	local bOk, szName = pcall(KFightSkill.GetSkillName, nId);
	if (bOk and type(szName) == "string" and szName ~= "") then return szName; end
	return "Chiêu " .. tostring(nId);
end

-- Chiêu nhân vật đã học (cùng nguồn với bảng kỹ năng của game: me.GetFightSkillList)
function tbXe:LearnedSkills()
	local tbIds, tbSeen = {}, {};
	for nGroup = -1, 5 do
		local bOk, tbList = pcall(me.GetFightSkillList, nGroup);
		if (bOk and type(tbList) == "table") then
			for _, tbSkill in pairs(tbList) do
				local nId = tbSkill.uId or tbSkill.nSkillId;
				if (nId and nId > 0 and (tbSkill.nLevel or 1) > 0 and not tbSeen[nId]) then
					tbSeen[nId] = true;
					table.insert(tbIds, nId);
				end
			end
		end
	end
	return tbIds;
end

-- Thẻ Kéo xe: ô chọn chiêu buff / hồi máu (mục đầu "(Không dùng)", sau đó các chiêu acc đã học)
function tbXe:FillBuffCombo()
	local tbIds = self:LearnedSkills();
	local _, _, szFirst = string.find(self.szSkills or "", "(%d+)");
	local nCur = tonumber(szFirst or "");
	local nSel = 0;   -- vị trí trong ô chọn, đánh số từ 0
	for i, nId in ipairs(tbIds) do
		if (nId == nCur) then nSel = i; end
	end
	if (nCur and nSel == 0) then
		table.insert(tbIds, nCur);   -- chiêu đã lưu nhưng không thấy trong danh sách đã học: vẫn hiện
		nSel = #tbIds;
	end
	self.tbBuffIds = tbIds;
	self.bFillingBuff = true;
	ClearComboBoxItem(self.UIGROUP, self.CMB_BUFF);
	ComboBoxAddItem(self.UIGROUP, self.CMB_BUFF, 1, "(Không dùng)");
	for i, nId in ipairs(tbIds) do
		ComboBoxAddItem(self.UIGROUP, self.CMB_BUFF, i + 1, SkillName(nId));
	end
	ComboBoxSelectItem(self.UIGROUP, self.CMB_BUFF, nSel);
	self.bFillingBuff = false;
end

-- Game có thể gọi các hàm giao diện trên một bản sao cửa sổ (kế thừa tbXe) thay vì chính tbXe.
-- Khi đó cấu hình sửa trong bảng (vd. thêm chiêu Thâu Thiên Hoán Nhật) chỉ nằm ở bản sao và được lưu
-- ra file, còn vòng đánh (chạy trên tbXe) vẫn dùng danh sách cũ tới lần vào game sau.
-- -> mọi hàm giao diện chuyển về tbXe (mang theo UIGROUP của cửa sổ).
local function ToMain(self, szWhere)
	if (self == tbXe) then return false; end
	local szGroup = rawget(self, "UIGROUP");
	if (szGroup) then tbXe.UIGROUP = szGroup; end
	if (not tbXe.bLoggedCopy) then
		tbXe.bLoggedCopy = true;
		tbXe:Log("GIAO DIEN: game goi " .. szWhere .. " tren ban sao cua so -> chuyen ve bang chinh"
			.. " (ban sao co danh sach chieu rieng=" .. tostring(rawget(self, "tbSkillList") ~= nil) .. ")");
	end
	return true;
end

function tbXe:OnComboBoxIndexChange(szWnd, nIndex)
	if (ToMain(self, "OnComboBoxIndexChange")) then return tbXe:OnComboBoxIndexChange(szWnd, nIndex); end
	if (szWnd == self.CMB_SKILL) then
		self.nCmbSel = nIndex + 1;   -- nIndex của game bắt đầu từ 0, tbCmbIds bắt đầu từ 1
	elseif (szWnd == self.CMB_BUFF and not self.bFillingBuff) then
		local nId = (nIndex > 0) and self.tbBuffIds and self.tbBuffIds[nIndex];
		self.szSkills = nId and tostring(nId) or "";
		self:Save();
	end
end

----------------------------------------------------------------------
-- Thẻ Kỹ năng: danh sách chiêu đánh của "Đánh theo khoảng cách"
----------------------------------------------------------------------
function tbXe:FillSkillCombo()
	self.tbCmbIds = self:LearnedSkills();
	ClearComboBoxItem(self.UIGROUP, self.CMB_SKILL);
	for i, nId in ipairs(self.tbCmbIds) do
		ComboBoxAddItem(self.UIGROUP, self.CMB_SKILL, i, SkillName(nId));
	end
	if (not self.nCmbSel or not self.tbCmbIds[self.nCmbSel]) then
		self.nCmbSel = (#self.tbCmbIds > 0) and 1 or nil;
	end
	if (self.nCmbSel) then
		ComboBoxSelectItem(self.UIGROUP, self.CMB_SKILL, self.nCmbSel - 1);   -- ô chọn của game đánh số từ 0
	end
	Edt_SetInt(self.UIGROUP, self.EDT_SKILLRANGE, self.nRangeInput or self.DEFAULT_RANGE);
end

function tbXe:RefreshSkillList()
	Lst_Clear(self.UIGROUP, self.LST_SKILL);
	for i, t in ipairs(self.tbSkillList or {}) do
		Lst_SetCell(self.UIGROUP, self.LST_SKILL, i, 0, SkillName(t[1]));
		Lst_SetCell(self.UIGROUP, self.LST_SKILL, i, 1, tostring(t[2]));
	end
	if (self.nSkillSel and self.tbSkillList[self.nSkillSel]) then
		Lst_SetCurKey(self.UIGROUP, self.LST_SKILL, self.nSkillSel);
	end
	TxtEx_SetText(self.UIGROUP, self.TXT_SKILLHINT,
		"<color=gray>Dùng cho \"Đánh theo khoảng cách\" (không dùng Ctrl+F, không lấy chiêu PK1/PK2). " ..
		"Ưu tiên: bùa chú -> chiêu 9x -> chiêu 5x, hồi xong là dùng ngay; chiêu nhập môn (và chiêu không có " ..
		"hồi chiêu) chỉ đánh lấp chỗ trống. Thêm lại một chiêu đã có để sửa tầm đánh.<color>");
end

function tbXe:SelectedSkillRow()
	local nKey = Lst_GetCurKey(self.UIGROUP, self.LST_SKILL);
	if (nKey and self.tbSkillList[nKey]) then return nKey; end
	return nil;
end

function tbXe:SkillAdd()
	local nId = self.nCmbSel and self.tbCmbIds and self.tbCmbIds[self.nCmbSel];
	if (not nId) then
		self:Info("Chưa chọn chiêu thức.");
		return;
	end
	local nRange = Clamp(Edt_GetInt(self.UIGROUP, self.EDT_SKILLRANGE), 50, 3000, self.DEFAULT_RANGE);
	self.nRangeInput = nRange;
	Edt_SetInt(self.UIGROUP, self.EDT_SKILLRANGE, nRange);
	for i, t in ipairs(self.tbSkillList) do
		if (t[1] == nId) then
			t[2] = nRange;   -- đã có: sửa tầm đánh
			self.nSkillSel = i;
			self:Save();
			self:RefreshSkillList();
			return;
		end
	end
	table.insert(self.tbSkillList, { nId, nRange });
	self.nSkillSel = #self.tbSkillList;
	self:ResetRotation();
	self:Save();
	self:RefreshSkillList();
end

function tbXe:SkillMove(nDelta)
	local i = self:SelectedSkillRow();
	if (not i) then
		self:Info("Chọn một chiêu trong danh sách trước.");
		return;
	end
	local j = i + nDelta;
	if (j < 1 or j > #self.tbSkillList) then return; end
	self.tbSkillList[i], self.tbSkillList[j] = self.tbSkillList[j], self.tbSkillList[i];
	self.nSkillSel = j;
	self:ResetRotation();
	self:Save();
	self:RefreshSkillList();
end

function tbXe:SkillDelete()
	local i = self:SelectedSkillRow();
	if (not i) then
		self:Info("Chọn một chiêu trong danh sách trước.");
		return;
	end
	table.remove(self.tbSkillList, i);
	self.nSkillSel = math.min(i, #self.tbSkillList);
	if (self.nSkillSel < 1) then self.nSkillSel = nil; end
	self:ResetRotation();
	self:Save();
	self:RefreshSkillList();
end

-- Tầm đánh của chiêu (theo thẻ Kỹ năng; không có thì tầm mặc định của Tự động đánh)
function tbXe:SkillRange(nId)
	for _, t in ipairs(self.tbSkillList or {}) do
		if (t[1] == nId) then return t[2]; end
	end
	return tonumber(AutoAi.MAX_SKILL_RANGE) or 600;
end

----------------------------------------------------------------------
-- Giao diện
----------------------------------------------------------------------
function tbXe:OnOpen()
	if (ToMain(self, "OnOpen")) then return tbXe:OnOpen(); end
	self:RefreshTeamList(true);
	if (not self.nListTimerId) then
		local function fnList()
			if (not tbXe:Visible()) then
				tbXe.nListTimerId = nil;
				return 0;
			end
			tbXe:RefreshTeamList();
		end
		self.nListTimerId = Ui.tbLogic.tbTimer:Register(2 * Env.GAME_FPS, fnList);
	end
	self:EnsureLoaded();
	self:FillForm();
	self:RefreshControls();
	self:ShowTab(self.szTab or "xe");
	TxtEx_SetText(self.UIGROUP, self.TXT_INFO, self.szInfo or "");
end

function tbXe:OnClose()
	if (ToMain(self, "OnClose")) then return tbXe:OnClose(); end
	-- các ô nhập luôn sửa được (kể cả khi đang theo sau): đóng bảng là áp dụng và lưu
	self:ReadForm();
	self:Save();
end

-- Ô tích thẻ Đối thủ: trả về true nếu szWnd là một ô của thẻ này
function tbXe:EnemyButton(szWnd, nParam)
	for _, tb in ipairs(self.ENEMY_BTNS) do
		if (szWnd == tb[1]) then
			self[tb[2]] = (nParam == 1) and 1 or 0;
			self:Save();
			self:Info((nParam == 1) and tb[3] or tb[4]);
			self:Log("DOI THU " .. tb[2] .. "=" .. self[tb[2]]);
			return true;
		end
	end
	return false;
end

function tbXe:OnButtonClick(szWnd, nParam)
	if (ToMain(self, "OnButtonClick")) then return tbXe:OnButtonClick(szWnd, nParam); end
	if (szWnd == self.BTN_CLOSE) then
		UiManager:CloseWindow(Ui.UI_KTKEOXE);
	elseif (szWnd == self.BTN_TABXE) then
		self:ShowTab("xe");
	elseif (szWnd == self.BTN_ONOFF) then
		self:SetOn(nParam);
	elseif (szWnd == self.BTN_TABENEMY) then
		self:ShowTab("enemy");
	elseif (szWnd == self.BTN_TABSKILL) then
		self:ShowTab("skill");
	elseif (self:EnemyButton(szWnd, nParam)) then
		-- ô của thẻ Đối thủ (đã xử lý trong EnemyButton)
	elseif (szWnd == self.BTN_SKILLADD) then
		self:SkillAdd();
	elseif (szWnd == self.BTN_SKILLUP) then
		self:SkillMove(-1);
	elseif (szWnd == self.BTN_SKILLDOWN) then
		self:SkillMove(1);
	elseif (szWnd == self.BTN_SKILLDEL) then
		self:SkillDelete();
	elseif (szWnd == self.BTN_MODEFIGHT) then
		-- tích: đánh theo chủ party; bỏ tích: chỉ đi theo (buff theo ô "Tự dùng chiêu buff")
		self.nMode = (nParam == 1) and 1 or 2;
		self:Save();
		if (self.nMode == 2 and self.bRunning == 1) then
			self:FightOff();
			self:StopManual();
		end
		self:Info((self.nMode == 1)
			and "Đánh theo đội trưởng: có đánh, ưu tiên mục tiêu đội trưởng đang đánh (bỏ qua các ô dưới)."
			or "Không đánh theo đội trưởng: chỉ đi theo (+ buff), không đánh.");
		self:Log("DOI THU nMode=" .. self.nMode);
	elseif (szWnd == self.BTN_BUFFON) then
		self.bBuff = nParam;
		self:Save();
	elseif (szWnd == self.BTN_REVIVE) then
		self.bRevive = nParam;
		self:Save();
	elseif (szWnd == self.BTN_STICK) then
		self.bStick = nParam;
		self:Save();
	elseif (szWnd == self.BTN_SAVETEAM) then
		self:SaveCurrentTeam();
	elseif (szWnd == self.BTN_QUICKTEAM) then
		self:QuickTeam();
	elseif (szWnd == self.BTN_CLEARTEAM) then
		self:ClearSavedTeam();
	elseif (szWnd == self.BTN_AUTOACCEPT) then
		self.bAutoAccept = nParam;
		self:Save();
		self:Info((nParam == 1) and "Tài khoản này: BẬT tự nhận lời mời của chủ party."
			or "Tài khoản này: TẮT tự nhận lời mời.");
		self:RefreshTeamList(true);
	elseif (szWnd == self.BTN_SELFFIGHT) then
		self:SetSelfFight(nParam);
	elseif (szWnd == self.BTN_FOOTFIGHT) then
		self.bFootFight = nParam;
		self:Save();
		self:Info((nParam == 1) and "Đánh dưới ngựa: xuống ngựa rồi mới đánh."
			or "Đánh trên ngựa: lên ngựa và đánh trên ngựa.");
	elseif (szWnd == self.BTN_REPAIR) then
		self.bRepair = nParam;
		self:Save();
		self.nRepairNext = 0;
		self:Info((nParam == 1) and "Tự sửa đồ bằng Kim Tê: BẬT (trang bị dưới 50% độ bền thì tạm tắt Ctrl+F để sửa)."
			or "Tự sửa đồ bằng Kim Tê: TẮT.");
	elseif (szWnd == self.BTN_AUTOSTART) then
		-- bật/tắt theo sau (thay cho nút Bắt đầu/Dừng)
		self.bAutoStart = nParam;
		self.bSuppressAuto = false;
		self:Save();
		if (nParam == 1) then
			self:Info("Tài khoản này: có tổ đội là tự theo sau chủ party.");
			pcall(self.AutoWatch, self);   -- bắt đầu ngay nếu đang trong đội
		else
			if (self.bRunning == 1) then
				self.bAutoStarted = false;
				self:Stop("Đã tắt theo sau.");
			else
				self:Info("Tài khoản này: không theo sau.");
			end
		end
	end
end

----------------------------------------------------------------------
-- Chạy / dừng
----------------------------------------------------------------------
-- Công tắc chung "Bật / Tắt Kéo xe"
function tbXe:IsOn()
	self:EnsureLoaded();
	return self.bOn ~= 0;
end

function tbXe:SetOn(nOn)
	self:EnsureLoaded();
	self.bOn = (nOn == 1) and 1 or 0;
	self:Save();
	self:Log("BAT/TAT keo xe bOn=" .. self.bOn);
	if (self:Visible()) then Btn_Check(self.UIGROUP, self.BTN_ONOFF, self.bOn); end
	if (self.bOn == 1) then
		self.bSuppressAuto = false;
		self:Info("Kéo xe: BẬT. Các chức năng trong Alt+K hoạt động trở lại.");
		UiManager:OpenWindow("UI_INFOBOARD", "<bclr=pink><color=white>Kéo xe: BẬT<color>");
		pcall(self.AutoWatch, self);   -- có tổ đội thì theo sau ngay
	else
		-- dừng mọi thứ plugin đang làm (không đụng Ctrl+F do người chơi tự bật)
		if (self.bRunning == 1) then self:Stop("Dừng theo sau."); end
		self.bAutoStarted = false;
		self:StopSelf();
		self:StopManual();
		self.tbTTPNav = nil;
		self:Info("Kéo xe: TẮT. Toàn bộ chức năng Alt+K ngừng trên nhân vật này (Alt+J hoặc tích lại để bật).");
		UiManager:OpenWindow("UI_INFOBOARD", "<bclr=blue><color=white>Kéo xe: TẮT<color>");
	end
end

-- Phím Alt+J: đảo công tắc chung Bật / Tắt Kéo xe
function tbXe:ToggleOn()
	self:EnsureLoaded();
	self:SetOn((self.bOn == 0) and 1 or 0);
end

function tbXe:Start()
	self:EnsureLoaded();
	if (self.bOn == 0) then
		self:Info("Kéo xe đang TẮT (Alt+J hoặc tích \"Bật Kéo xe\" trong Alt+K để bật).");
		return;
	end
	self.bRunning  = 1;
	self.nLastPath = 0;
	self.tbPathTarget = nil;
	self.tbLeaderSeen = nil;
	self.nLeaderMoveAt = 0;
	if (self.bStick == nil) then self.bStick = 1; end
	self.nLastGoto = 0;
	self.nLastBuff = 0;
	self.nBuffIdx  = 0;
	self.szLastErr = nil;
	self:RegisterFollowTimer();
	local szMode = (self.nMode == 1) and "đánh theo" or "chỉ đi theo + buff";
	self:Info("Bắt đầu kéo xe, chế độ " .. szMode .. ".");
	UiManager:OpenWindow("UI_INFOBOARD", "<bclr=pink><color=white>Bắt đầu kéo xe<color>");
	self:SetStatus("Đang chạy");
	if (self:Visible()) then self:RefreshControls(); end
end

-- bFromTimer = 1 khi gọi trong OnTimer (OnTimer tự trả 0 để huỷ hẹn giờ)
function tbXe:Stop(szReason, bFromTimer)
	self.bRunning = 0;
	if (self.nTimerId and bFromTimer ~= 1) then
		Ui.tbLogic.tbTimer:Close(self.nTimerId);
	end
	self.nTimerId = nil;
	self:FightOff();
	self:Info(szReason or "Đã dừng.");
	UiManager:OpenWindow("UI_INFOBOARD", "<bclr=blue><color=white>Dừng kéo xe<color>");
	self:SetStatus("Đang dừng");
	if (self:Visible()) then self:RefreshControls(); end
end

function tbXe:Toggle()
	if (self.bRunning == 1) then
		self:Stop("Đã dừng.");
	else
		self:Start();
	end
end

----------------------------------------------------------------------
-- Tìm chủ party
----------------------------------------------------------------------
-- Trả về tên người cần theo, hoặc nil + lý do
function tbXe:GetLeaderName()
	local szWant = self.szLeader or "";
	szWant = string.gsub(szWant, "^%s*(.-)%s*$", "%1");
	local _, tbList = me.GetTeamInfo();
	if (not tbList or #tbList == 0) then
		return nil, "Chưa vào tổ đội";
	end
	if (szWant ~= "") then
		if (szWant == me.szName) then
			return nil, "Tên cần theo là chính mình";
		end
		return szWant;
	end
	local tbLeader = tbList[1];
	if (not tbLeader or not tbLeader.szName) then
		return nil, "Không đọc được chủ party";
	end
	if (tbLeader.szName == me.szName) then
		return nil, "Bạn đang là chủ party";
	end
	return tbLeader.szName;
end

-- Bản đồ của chủ party (từ thông tin tổ đội)
function tbXe:GetLeaderMap(szLeader)
	local tbMember = me.GetTeamMemberInfo() or {};
	for _, tbM in ipairs(tbMember) do
		if (tbM.szName == szLeader) then
			return tbM.nMapId;
		end
	end
	return nil;
end

-- Vị trí chủ party trên cùng bản đồ.
-- Trả về: pNpc (nếu đang thấy), nWorldX, nWorldY
function tbXe:FindLeaderOnMap(szLeader)
	local tbAround = KNpc.GetAroundNpcList(me, 1000) or {};
	for _, pNpc in ipairs(tbAround) do
		if (pNpc.szName == szLeader) then
			local _, nX, nY = pNpc.GetWorldPos();
			return pNpc, nX, nY;
		end
	end
	local tbSync = SyncNpcInfo();
	if (tbSync) then
		for _, tbInfo in ipairs(tbSync) do
			if (tbInfo and tbInfo.szName == szLeader) then
				return nil, tbInfo.nX / 2, tbInfo.nY;
			end
		end
	end
	return nil, nil, nil;
end

----------------------------------------------------------------------
-- Buff / hồi máu
----------------------------------------------------------------------
-- Buff bằng DoAttack(chiêu, bản thân) làm game giữ chính mình làm mục tiêu và cứ thế dùng lại chiêu buff
-- (không đánh quái nữa). Chiêu đã ra (sau BUFF_HOLD giây, trước khi hết động tác để game không lặp lại)
-- thì bỏ mục tiêu đó; thấy game đang giữ chính mình làm mục tiêu (vd. còn sót từ trước) cũng bỏ luôn.
tbXe.BUFF_HOLD = 0.5;   -- giây
-- Chiêu buff ra bằng me.UseSkill như Ctrl+F gốc (không qua DoAttack vào bản thân, vốn làm game giữ
-- bản thân làm mục tiêu và lặp lại chiêu buff thay cho chiêu đánh): 98 = Từ Hàng Phổ Độ (Nga My)
tbXe.BUFF_USESKILL = { [98] = true };
tbXe.BUFF_WAIT = 1.5;   -- giây chờ xong động tác đánh trước khi dùng chiêu hồi máu

function tbXe:ReleaseBuffTarget()
	local nNow = GetFrame and (GetFrame() / Env.GAME_FPS) or GetTime();
	local bRelease = false;
	if (self.nBuffAt) then
		if (nNow - self.nBuffAt < self.BUFF_HOLD) then return; end
		bRelease = true;
	else
		local bOk, bSelf = pcall(function()
			local pSel = me.GetSelectNpc();
			local nSelf = AutoAi.GetSelfIndex();
			return pSel and nSelf and nSelf > 0 and pSel.nIndex == nSelf;
		end);
		bRelease = bOk and bSelf == true;
	end
	if (bRelease) then
		if (self.nBuffSkill) then
			local nCan = me.CanCastSkill(self.nBuffSkill);
			self:Log(string.format("BUFF chieu=%d: %s (game=%s, mana %s->%s)", self.nBuffSkill,
				(nCan ~= 1 or (me.nCurMana or 0) < (self.nBuffMana or 0)) and "DA RA" or "chua thay ra",
				tostring(nCan), tostring(self.nBuffMana), tostring(me.nCurMana)));
			self.nBuffSkill = nil;
		end
		self.nBuffAt = nil;
		AutoAi.SetTargetIndex(0);
		self.nLastIssued = nil;      -- lượt sau đặt lại chiêu đánh + mục tiêu
		self.nManualTarget = nil;
		self.nSelfTarget = nil;
	end
end

function tbXe:DoBuff(nTargetMpsX, nTargetMpsY)
	self:ReleaseBuffTarget();
	if (self.nBuffAt) then return; end   -- đang buff dở
	if (self.nBuffWait and (self.bBuff ~= 1
		or (GetFrame and (GetFrame() / Env.GAME_FPS) or GetTime()) - self.nBuffWait > self.BUFF_WAIT + 0.5)) then
		self.nBuffWait = nil;   -- tắt buff / chờ quá lâu: thôi chờ
	end
	if (self.bBuff ~= 1) then return; end
	local nNow = GetTime();
	if (nNow - self.nLastBuff < self.nInterval) then return; end
	local tbSkills = ParseSkills(self.szSkills);
	if (#tbSkills == 0) then return; end
	-- thử lần lượt từ chiêu kế tiếp, dùng chiêu đầu tiên đang dùng được
	for k = 1, #tbSkills do
		self.nBuffIdx = math.mod(self.nBuffIdx, #tbSkills) + 1;
		local nSkill = tbSkills[self.nBuffIdx];
		if (me.CanCastSkill(nSkill) == 1) then
			-- như chiêu hỗ trợ của Ctrl+F: ra chiêu nhắm vào chính mình (vd. Từ Hàng Phổ Độ hồi máu
			-- đồng đội xung quanh). me.UseSkill cần toạ độ màn hình nên không dùng toạ độ bản đồ được.
			local nSelf = AutoAi.GetSelfIndex and AutoAi.GetSelfIndex();
			if (self.BUFF_USESKILL[nSkill]) then
				-- chiêu hồi máu toả quanh mình (Từ Hàng Phổ Độ): ra 1 lần như Ctrl+F gốc (auto_fight.lua dùng
				-- me.UseSkill(98, GetCursorPos())), không đổi chiêu đánh / mục tiêu -> vẫn đánh bằng chiêu khác.
				-- Lệnh gửi lúc đang dở động tác đánh sẽ bị game bỏ: ngưng ra lệnh đánh (tối đa BUFF_WAIT giây)
				-- cho xong động tác rồi mới dùng.
				local nNowF = GetFrame and (GetFrame() / Env.GAME_FPS) or GetTime();   -- NowSec khai báo sau
				if (self:IsCasting() == true) then
					if (not self.nBuffWait) then
						self.nBuffWait = nNowF;
						if (me.nAutoFightState == 1) then   -- Ctrl+F: cho AI nghỉ để không ra lệnh đánh tiếp
							AutoAi.sleep_counter = math.max(tonumber(AutoAi.sleep_counter) or 0, 3);
						end
						pcall(AutoAi.SetTargetIndex, 0);
						self.nLastIssued, self.nManualTarget = nil, nil;
					end
					if (nNowF - self.nBuffWait < self.BUFF_WAIT) then return; end
				end
				self.nBuffWait = nil;
				local nMana = me.nCurMana;
				me.UseSkill(nSkill, GetCursorPos());
				self:Log(string.format("BUFF UseSkill chieu=%d (mana %s->%s, nDoing=%s)", nSkill,
					tostring(nMana), tostring(me.nCurMana), tostring(me.GetNpc().nDoing)));
				self.nLastBuff = nNow;
				return;   -- giữ nguyên chiêu đánh + mục tiêu đang đặt
			elseif (nSelf and nSelf > 0) then
				-- Ctrl+F đang chạy: cho AI của game nghỉ vài lượt như chính Ctrl+F làm khi dùng chiêu hỗ trợ,
				-- không thì AI đặt lại mục tiêu + chiêu đánh ngay và lệnh buff bị bỏ
				if (me.nAutoFightState == 1) then
					AutoAi.sleep_counter = math.max(tonumber(AutoAi.sleep_counter) or 0, 3);
				end
				self.nBuffSkill, self.nBuffMana = nSkill, me.nCurMana;
				self:Log(string.format("BUFF ra lenh chieu=%d (Ctrl+F=%s, nDoing=%s)", nSkill,
					tostring(me.nAutoFightState), tostring(me.GetNpc().nDoing)));
				AutoAi.DoAttack(nSkill, nSelf);
				self.nBuffAt = GetFrame and (GetFrame() / Env.GAME_FPS) or GetTime();
			else
				me.UseSkill(nSkill, GetCursorPos());
			end
			self.nLastBuff = nNow;
			self.nLastIssued = nil;   -- lượt sau đặt lại chiêu đánh + mục tiêu ngay
			return;
		end
	end
	-- không chiêu nào dùng được: ghi lý do (mỗi 10 giây một lần)
	if (nNow - (self.nBuffWhyAt or 0) >= 10) then
		self.nBuffWhyAt = nNow;
		local tb = {};
		for _, n in ipairs(tbSkills) do table.insert(tb, n .. ":game=" .. tostring(me.CanCastSkill(n))); end
		self:Log("BUFF chua dung duoc: " .. table.concat(tb, ", ") .. " ngua=" .. tostring(self:IsRiding()));
	end
end

----------------------------------------------------------------------
-- Vòng lặp chính
----------------------------------------------------------------------

tbXe.PATH_MIN_GAP  = 0.25;  -- không tìm đường lại nhanh hơn mức này
tbXe.PATH_MAX_GAP  = 0.6;   -- dù chủ party đứng yên, vẫn tìm đường lại sau mức này
tbXe.MOVE_HOLD     = 0.5;   -- chủ party đổi vị trí trong khoảng này thì coi là đang đi
tbXe.HORSE_DIST    = 800;   -- chủ party xa hơn mức này thì lên ngựa

-- Ghi nhận vị trí chủ party, trả về true nếu chủ party đang di chuyển
function tbXe:TrackLeader(nLX, nLY)
	local nNow = NowSec();
	local tbSeen = self.tbLeaderSeen;
	if (not tbSeen or math.abs(tbSeen[1] - nLX) > 0.5 or math.abs(tbSeen[2] - nLY) > 0.5) then
		self.tbLeaderSeen = { nLX, nLY };
		self.nLeaderMoveAt = nNow;
	end
	return (nNow - (self.nLeaderMoveAt or 0)) < self.MOVE_HOLD;
end

----------------------------------------------------------------------
-- Tống Kim: hậu doanh (khu an toàn) là vùng kín, chỉ ra được qua điểm trap "houying -> daying/qianying"
-- (server dịch chuyển ra đại doanh). Tìm đường thường không tới được chủ party ở ngoài, nên khi
-- đang ở hậu doanh (nFightState = 0) mà chạy mãi không lại gần được chủ party thì đi tới điểm ra gần nhất.
-- Toạ độ (ô bản đồ) lấy từ setting\map\map_info\<bản đồ>\trap\houying*.txt của server.
----------------------------------------------------------------------
local BT_EXIT_SHANGU   = { {1881,2821}, {1930,2871}, {1381,3782}, {1418,3817} };
local BT_EXIT_XIBEI    = { {1789,2928}, {1829,2969}, {1486,3544}, {1532,3588} };
local BT_EXIT_XIAGU    = { {2411,3405}, {2411,3354}, {1827,4057}, {1832,4127} };
local BT_EXIT_PINGYUAN = { {2005,2742}, {1606,3166} };
tbXe.BT_EXITS = {};
for _, t in ipairs({
	{ BT_EXIT_SHANGU,   { 187, 263, 284, 188, 264, 290, 189, 265, 295 } },
	{ BT_EXIT_XIBEI,    { 190, 266, 285, 191, 267, 291, 192, 268, 296, 1629, 1630, 1631, 1632, 1633, 1634 } },
	{ BT_EXIT_XIAGU,    { 193, 269, 286, 194, 270, 292, 195, 271, 297 } },
	{ BT_EXIT_PINGYUAN, { 1635, 1636, 1637, 1638, 1639, 1640, 1641, 1642, 1643 } },
}) do
	for _, nMap in ipairs(t[2]) do tbXe.BT_EXITS[nMap] = t[1]; end
end
tbXe.BT_STUCK_TIME = 2;    -- giây chạy mà không lại gần chủ party hơn -> coi là kẹt trong hậu doanh
tbXe.BT_NOPROG     = 1.5;  -- giây không lại gần cổng -> đổi cách đi (tìm đường <-> đi thẳng)
tbXe.BT_RETRY      = 6;   -- giây đứng ở điểm ra mà chưa ra được (đang chờ hồi sức) -> bước ra rồi vào lại

function tbXe:BattleExits()
	local nMap;
	if (me.GetMapTemplateId) then
		local bOk, n = pcall(me.GetMapTemplateId);
		if (bOk) then nMap = n; end
	end
	local tbExits = nMap and self.BT_EXITS[nMap];
	if (not tbExits) then tbExits = self.BT_EXITS[(me.GetWorldPos())]; end
	return tbExits;
end

-- Trả về true nếu đang lo việc ra khỏi hậu doanh (không tìm đường tới chủ party lượt này)
-- Server: chết trong Tống Kim thì hồi sinh ở hậu doanh nhưng KHÔNG đặt lại nFightState = 0
-- (chỉ cổng vào hậu doanh mới đặt) -> sau khi chết phải tự nhớ là đang ở hậu doanh (bBtDied).
tbXe.BT_JUMP = 15;   -- vị trí nhảy xa hơn số ô này giữa hai lượt = đã được dịch chuyển ra ngoài
tbXe.BT_NEAR = 6;    -- đã tới sát chủ party trong khoảng này (ô) = không còn kẹt trong hậu doanh
                     -- (nhật ký thật: chủ party đứng ngoài tường chỉ cách 17 ô mà vẫn kẹt)

-- Gọi mỗi lượt khi đang nhớ "vừa chết trong Tống Kim": vị trí nhảy xa trong thời gian ngắn = đã qua cổng
-- (kể cả người chơi tự bấm đi ra) -> bỏ nhớ
function tbXe:BtTrackJump()
	if (not self.bBtDied) then self.tbBtPos = nil; return; end
	local nNow = NowSec();
	local _, nMX, nMY = me.GetWorldPos();
	local t = self.tbBtPos;
	if (t and nNow - t[3] <= 1.5 and math.sqrt((nMX - t[1]) ^ 2 + (nMY - t[2]) ^ 2) > self.BT_JUMP) then
		self:Log(string.format("TONG KIM vi tri nhay (%d,%d)->(%d,%d): da qua cong, khong con o hau doanh",
			t[1], t[2], nMX, nMY));
		self.bBtDied, self.tbBtExit, self.tbBtPos = nil, nil, nil;
		return;
	end
	self.tbBtPos = { nMX, nMY, nNow };
end
function tbXe:BattleExit(nLX, nLY)
	local tbExits = self:BattleExits();
	if (not tbExits) then self.bBtDied = nil; end
	local _, nMX, nMY = me.GetWorldPos();
	local nD = math.sqrt((nLX - nMX) ^ 2 + (nLY - nMY) ^ 2);
	if (self.bBtDied and nD <= self.BT_NEAR) then
		self:Log("TONG KIM da toi gan chu party sau khi chet -> coi nhu da ra hau doanh");
		self.bBtDied = nil;
	end
	local w = self.tbBtExit;
	-- đang chạy ra cổng mà vị trí nhảy xa: đã qua cổng (dịch chuyển ra đại doanh)
	if (w and w.tbGo and w.nMX and math.sqrt((nMX - w.nMX) ^ 2 + (nMY - w.nMY) ^ 2) > self.BT_JUMP) then
		self:Log(string.format("TONG KIM da ra khoi hau doanh (dich chuyen toi (%d,%d), nFightState=%s)",
			nMX, nMY, tostring(me.nFightState)));
		self.bBtDied, self.tbBtExit = nil, nil;
		return false;
	end
	if (not tbExits or (me.nFightState ~= 0 and not self.bBtDied)) then
		if (w and w.tbGo) then
			self:Log("TONG KIM da ra khoi hau doanh (nFightState=" .. tostring(me.nFightState) .. ")");
		end
		self.tbBtExit = nil;
		return false;
	end
	local nNow = NowSec();
	-- lâu không phải chạy theo (đang đứng cạnh chủ party): đo lại từ đầu
	if (not w or (not w.tbGo and nNow - (w.nLastCall or 0) > 2)) then
		w = { nBest = nD, nBestAt = nNow };
		self.tbBtExit = w;
	end
	w.nLastCall = nNow;
	w.nMX, w.nMY = nMX, nMY;
	if (not w.tbGo) then
		-- còn đang lại gần chủ party: cứ đi bình thường
		if (nD < w.nBest - 3) then
			w.nBest, w.nBestAt = nD, nNow;
			return false;
		end
		if (nNow - w.nBestAt < self.BT_STUCK_TIME) then return false; end
		local nBestD;
		for _, p in ipairs(tbExits) do
			local d = (p[1] - nMX) ^ 2 + (p[2] - nMY) ^ 2;
			if (not nBestD or d < nBestD) then nBestD, w.tbGo = d, p; end
		end
		w.nArriveAt, w.nPathAt = nil, 0;
		self:Info("Đang ở hậu doanh Tống Kim, chạy ra điểm ra trận để theo chủ party.");
		self:Log(string.format("TONG KIM ra hau doanh: toi (%d,%d), dang o (%d,%d), chu party (%d,%d), nFightState=%s, vua_chet=%s",
			w.tbGo[1], w.tbGo[2], nMX, nMY, nLX, nLY, tostring(me.nFightState), tostring(self.bBtDied == true)));
	end
	local p = w.tbGo;
	local nToExit = math.sqrt((p[1] - nMX) ^ 2 + (p[2] - nMY) ^ 2);
	if (nNow - (w.nLogAt or 0) >= 2) then
		w.nLogAt = nNow;
		local bOkM, nTpl = pcall(me.GetMapTemplateId);
		self:Log(string.format("TONG KIM dang ra: ban do=%s/%s o (%d,%d) diem ra (%d,%d) con %.1f o, nFightState=%s, hop thoai=%s, nDoing=%s, cach=%s",
			tostring(bOkM and nTpl), tostring((me.GetWorldPos())), nMX, nMY, p[1], p[2], nToExit, tostring(me.nFightState),
			tostring(UiManager:WindowVisible(Ui.UI_SAYPANEL)), tostring(me.GetNpc().nDoing),
			w.bStraight and "di thang" or "tim duong"));
	end
	if (nToExit <= 2) then
		-- đứng trên điểm ra mà chưa được dịch chuyển (vd. "Hãy nghỉ ngơi ... giây"): chờ rồi bước ra, vào lại
		w.nArriveAt = w.nArriveAt or nNow;
		if (nNow - w.nArriveAt >= self.BT_RETRY) then
			w.nArriveAt = nil;
			if (UiManager:WindowVisible(Ui.UI_SAYPANEL) == 1) then UiManager:CloseWindow(Ui.UI_SAYPANEL); end
			local nBX, nBY = nMX + (nMX - nLX > 0 and 6 or -6), nMY + (nMY - nLY > 0 and 6 or -6);
			me.AutoPath(math.floor(nBX), math.floor(nBY));
			w.nPathAt = nNow + 1.5;   -- để bước ra xong rồi mới quay lại điểm ra
		end
		return true;
	end
	-- Nhật ký game thật: me.AutoPath tới ô cổng có lúc không làm nhân vật đi (đứng yên nhiều giây).
	-- Không lại gần cổng thêm 1 ô trong BT_NOPROG giây thì đổi cách: đi thẳng (AiAutoMoveTo, như tool
	-- Vượt Rào của game) <-> tìm đường.
	if (not w.nProgBest or nToExit < w.nProgBest - 1) then
		w.nProgBest, w.nProgAt = nToExit, nNow;
	elseif (nNow - (w.nProgAt or nNow) >= self.BT_NOPROG) then
		w.bStraight = not w.bStraight;
		w.nProgBest, w.nProgAt, w.nPathAt = nToExit, nNow, 0;
		self:Log("TONG KIM khong tien gan cong, doi cach di: " .. (w.bStraight and "di thang" or "tim duong"));
	end
	if (nNow >= (w.nPathAt or 0)) then
		if (w.bStraight) then
			w.nPathAt = nNow + 0.5;
			pcall(AutoAi.AiAutoMoveTo, p[1] * 32 + 16, p[2] * 32 + 16);
		else
			w.nPathAt = nNow + 1;
			me.AutoPath(p[1], p[2]);
		end
	end
	return true;
end

-- Chạy về phía chủ party; tìm đường lại khi chủ party đổi chỗ để bám liên tục
function tbXe:GoToLeaderPos(nX, nY, nDist)
	local bOkBt, bBt = pcall(self.BattleExit, self, nX, nY);
	if (bOkBt and bBt) then return; end
	local nNow = NowSec();
	local tbT = self.tbPathTarget;
	local bTargetMoved = (not tbT) or ((tbT[1] - nX) ^ 2 + (tbT[2] - nY) ^ 2 > 1);
	local nGap = nNow - (self.nLastPath or 0);
	if ((bTargetMoved and nGap >= self.PATH_MIN_GAP) or nGap >= self.PATH_MAX_GAP) then
		self.nLastPath = nNow;
		self.tbPathTarget = { nX, nY };
		me.AutoPath(math.floor(nX), math.floor(nY));
	end
	-- ở xa thì lên ngựa cho kịp (dùng chung cách nhận biết ngựa và chống bấm 2 lần với lúc đánh)
	if (self.bStick == 1 and (not nDist or nDist > self.HORSE_DIST)
		and not self:IsRiding() and self:HasHorse()) then
		self:SwitchHorse();
	end
end

----------------------------------------------------------------------
-- Bơm máu/mana khi plugin tự điều khiển (bám theo chủ party, đánh theo khoảng cách): ngưỡng lấy theo bảng Ctrl+F.
----------------------------------------------------------------------
tbXe.MANUAL_GAP   = 0.5;   -- giây giữa hai lệnh đánh cùng một mục tiêu
tbXe.POTION_GAP   = 1.5;   -- giây giữa hai lần uống bình
tbXe.PICK_GAP     = 1.0;   -- giây giữa hai lần nhặt đồ khi hết quái

function tbXe:AutoPotion()
	local nNow = NowSec();
	if (nNow - (self.nLastPotion or 0) < self.POTION_GAP) then return; end
	local nLifePct = me.nMaxLife > 0 and (me.nCurLife * 100 / me.nMaxLife) or 100;
	local nManaPct = me.nMaxMana > 0 and (me.nCurMana * 100 / me.nMaxMana) or 100;
	local nLifeLimit = tonumber(AutoAi.life_left) or 50;
	local nManaLimit = tonumber(AutoAi.MANA_LEFT) or 20;
	if (nLifePct < nLifeLimit) then
		self.nLastPotion = nNow;
		AutoAi.Eat(1);
	elseif (nManaPct < nManaLimit) then
		self.nLastPotion = nNow;
		AutoAi.Eat(2);
	end
end

----------------------------------------------------------------------
-- Ngựa: ô "Đánh dưới ngựa" (tích = xuống ngựa rồi đánh, bỏ tích = đánh trên ngựa)
----------------------------------------------------------------------

-- Đang cưỡi ngựa? Đọc cả hàm IsRideHorse() (plugin Theo sau của client dùng) lẫn trường nIsRideHorse
function tbXe:IsRiding()
	local pNpc = me.GetNpc();
	if (not pNpc) then return false; end
	local bRide;
	local bOk, nRide = pcall(pNpc.IsRideHorse);
	if (bOk and nRide == 1) then
		bRide = true;
	else
		bRide = (pNpc.nIsRideHorse == 1);
	end
	-- ghi lại lúc trạng thái ngựa đổi (server tính thời gian hồi lên/xuống ngựa từ lúc này)
	if (self.bLastRide ~= nil and self.bLastRide ~= bRide) then
		self.nRideChangeAt = NowSec();
	end
	self.bLastRide = bRide;
	return bRide;
end

-- Tài khoản phụ tích "Đánh dưới ngựa": chỉ xuống ngựa khi có quái đánh được trong bán kính đánh
-- quanh chủ party (không tính quái phản đòn). Trả về true nếu vừa xuống ngựa.
function tbXe:DismountForFight(nLMpsX, nLMpsY)
	if (self.bFootFight ~= 1 or not nLMpsX or not self:IsRiding()) then
		return false;
	end
	if (not self:PickTargetAround(nLMpsX, nLMpsY, self.nFight, nil)) then
		return false;   -- chưa thấy quái: vẫn ngồi trên ngựa
	end
	return self:SwitchHorse();
end

function tbXe:HasHorse()
	local bOk, pHorse = pcall(function()
		return me.GetItem(Item.ROOM_EQUIP, Item.EQUIPPOS_HORSE, 0);
	end);
	return bOk and pHorse ~= nil;
end

-- Chiêu không dùng được khi đang cưỡi ngựa (cùng thông tin plugin Tự động đánh kiểm tra)
local function SkillNeedsFoot(nId)
	local bOk, tbInfo = pcall(KFightSkill.GetSkillInfo, nId, 1);
	return bOk and type(tbInfo) == "table" and tbInfo.nHorseLimited == 1;
end

-- Lên/xuống ngựa sớm nhất có thể. Server có thời gian hồi giữa 2 lần đổi ngựa ("Bạn quá mệt, không thể
-- xuống ngựa"), con số nằm trong engine nên plugin tự dò:
--   - tính từ lúc trạng thái ngựa đổi thật, chờ nHorseGap giây (bắt đầu HORSE_GAP_MIN);
--   - bấm mà sau HORSE_CONFIRM giây trạng thái không đổi = bị từ chối -> tăng nHorseGap thêm HORSE_GAP_STEP
--     (tối đa HORSE_GAP_MAX). Sau vài lần sẽ chờ vừa đủ.
--   - lệnh trước chưa có tác dụng thì không bấm thêm (tránh lên rồi xuống lại).
tbXe.HORSE_CONFIRM  = 0.8;   -- giây
tbXe.HORSE_GAP_MIN  = 1.0;
tbXe.HORSE_GAP_STEP = 0.5;
tbXe.HORSE_GAP_MAX  = 3.0;

function tbXe:SwitchHorse()
	local nNow = NowSec();
	local bRiding = self:IsRiding();
	local p = self.tbHorsePend;
	if (p) then
		if (p.bFrom ~= bRiding) then
			self.tbHorsePend = nil;   -- lệnh trước đã có tác dụng
		elseif (nNow - p.nAt < self.HORSE_CONFIRM) then
			return false;             -- lệnh trước đang chờ game thực hiện
		else
			-- bị từ chối (quá mệt): chờ lâu hơn ở các lần sau
			self.nHorseGap = math.min((self.nHorseGap or self.HORSE_GAP_MIN) + self.HORSE_GAP_STEP, self.HORSE_GAP_MAX);
			self.nRideChangeAt = math.max(self.nRideChangeAt or -100, p.nAt);
			self.tbHorsePend = nil;
		end
	end
	if (nNow - (self.nRideChangeAt or -100) < (self.nHorseGap or self.HORSE_GAP_MIN)) then
		return false;   -- chưa hết thời gian hồi đổi ngựa
	end
	self.tbHorsePend = { bFrom = bRiding, nAt = nNow };
	self:Log(string.format("NGUA bam %s (cho hoc duoc=%.1f)", bRiding and "xuong" or "len", self.nHorseGap or self.HORSE_GAP_MIN));
	Switch("horse");
	return true;
end

-- Danh sách chiêu đánh: chỉ các chiêu ở thẻ Kỹ năng (không lấy chiêu PK1/PK2 của Ctrl+F)
function tbXe:AttackSkillList()
	local tbList = {};
	for _, t in ipairs(self.tbSkillList or {}) do table.insert(tbList, t[1]); end
	return tbList;
end

-- Chiêu dùng được ngay: giống Ctrl+F chỉ hỏi game CanCastSkill (thiếu mana thì uống bình, không bỏ chiêu)
local function SkillReady(nId)
	return me.CanCastSkill(nId) == 1;
end

-- Có chiêu nào đánh được trên ngựa không
function tbXe:HasMountedSkill()
	for _, nId in ipairs(self:AttackSkillList()) do
		if (SkillReady(nId) and not SkillNeedsFoot(nId)) then return true; end
	end
	return false;
end

-- Trước khi đánh: lên/xuống ngựa theo ô "Đánh dưới ngựa". Trả về true nếu vừa đổi (đánh ở tick sau).
--   tích  : đang cưỡi thì xuống
--   bỏ tích: chưa cưỡi, có ngựa và có chiêu đánh được trên ngựa thì lên
function tbXe:PrepareMount()
	local bRiding = self:IsRiding();
	if (self.bFootFight == 1 and bRiding) then
		return self:SwitchHorse();
	end
	if (self.bFootFight ~= 1 and not bRiding and self:HasHorse() and self:HasMountedSkill()) then
		return self:SwitchHorse();
	end
	return false;
end

----------------------------------------------------------------------
-- Xoay chiêu theo thẻ Kỹ năng
--   Bùa chú -> chiêu 9x -> chiêu 5x: hồi xong là dùng ngay (xem PickFromRotation).
--   Chiêu nhập môn (và chiêu không có hồi chiêu): chỉ đánh lấp chỗ trống khi các chiêu trên đang hồi.
--   Không có quái quá ROT_RESET giây (hoặc sửa danh sách) thì lần sau lại bắt đầu từ đầu danh sách.
----------------------------------------------------------------------
tbXe.ROT_RESET = 8;     -- giây

function tbXe:HasSkillList()
	return type(self.tbSkillList) == "table" and #self.tbSkillList > 0;
end

-- Chiêu chỉ đặt được vào ô tay phải (cột LRSkill = 2 trong setting\fightskill\skill.txt),
-- vd. bùa chú Lệ Ma Đoạt Hồn (154). Game không nhận các chiêu này qua SetActiveSkill (ô tay trái)
-- nên phải ra chiêu bằng lệnh DoAttack, như chiêu hỗ trợ của Ctrl+F.
tbXe.SKILL_FILE  = "\\setting\\fightskill\\skill.txt";
tbXe.COL_SKILLID = 3;    -- cột SkillId (đánh số từ 1)
tbXe.COL_LRSKILL = 25;   -- cột LRSkill
tbXe.RIGHT_GAP   = 10;   -- giây: chiêu tay phải không có hồi chiêu (bùa chú) thì dùng lại sau mức này

tbXe.COL_REQLEVEL = 55;  -- cột ReqLevel (cấp học chiêu: 10 = nhập môn, 50 = 5x, 90 = 9x...)

-- Đọc skill.txt một lượt: chiêu chỉ tay phải (bùa chú) + cấp học của từng chiêu (tbXe.tbReqLevel)
local function LoadRightOnly()
	local tbRight, tbReq = {}, {};
	tbXe.tbReqLevel = tbReq;
	if (not KIo or not KIo.OpenTabFile) then return tbRight; end
	local pFile = KIo.OpenTabFile(tbXe.SKILL_FILE);
	if (not pFile) then return tbRight; end
	pcall(function()
		for i = 2, pFile.GetHeight() do
			local nId = pFile.GetInt(i, tbXe.COL_SKILLID);
			if (nId and nId > 0) then
				if (pFile.GetInt(i, tbXe.COL_LRSKILL) == 2) then tbRight[nId] = true; end
				tbReq[nId] = pFile.GetInt(i, tbXe.COL_REQLEVEL) or 0;
			end
		end
	end);
	if (KIo.CloseTabFile) then KIo.CloseTabFile(pFile); end
	return tbRight;
end

local function IsRightOnly(nId)
	if (not tbXe.tbRightOnly) then tbXe.tbRightOnly = LoadRightOnly(); end
	return tbXe.tbRightOnly[nId] == true;
end
tbXe.IsRightOnly = IsRightOnly;

-- Hạng chiêu để xếp ưu tiên: 4 = bùa chú (chiêu tay phải), 3 = 9x trở lên (cấp học >= 90),
-- 2 = 5x (50..89; chiêu không rõ cấp học cũng xếp ở đây), 1 = nhập môn (cấp học < 50)
-- Chiêu đã được chỉ rõ (người chơi xác nhận), dùng thay cho cách tự đoán theo dữ liệu:
--   4 = bùa chú, 2 = chiêu đánh 5x (hồi xong dùng ngay), 1 = chiêu đánh 1x (chỉ lấp chỗ trống)
tbXe.SKILL_ROLE = {
	-- Minh Giáo
	[205] = 1,   -- Thánh Hỏa Phần Tâm (1x)
	[208] = 2,   -- Vạn Vật Câu Phần (5x)
	[210] = 4,   -- Càn Khôn Đại Na Di (bùa chú)
	[770] = 4,   -- Thâu Thiên Hoán Nhật (bùa chú)
	-- Thiên Nhẫn
	[151] = 1,   -- Đạn Chỉ Liệt Diệm (1x)
	[153] = 2,   -- Thôi Sơn Điền Hải (5x)
	[494] = 4,   -- Hỏa Liên Phần Hoa (bùa chú)
};

function tbXe:SkillTier(nId)
	if (self.SKILL_ROLE[nId]) then return self.SKILL_ROLE[nId]; end
	if (IsRightOnly(nId)) then return 4; end
	if (not tbXe.tbReqLevel) then LoadRightOnly(); end
	local nReq = (tbXe.tbReqLevel or {})[nId] or 0;
	if (nReq >= 90) then return 3; end
	if (nReq >= 50 or nReq <= 0) then return 2; end
	return 1;
end

-- Chiêu "hồi xong là dùng ngay": bùa chú, và chiêu 5x / 9x có hồi chiêu.
-- Còn lại (chiêu nhập môn, chiêu không có hồi chiêu) chỉ đánh lấp chỗ trống.
function tbXe:IsPriority(nId, bRiding)
	local nTier = self:SkillTier(nId);
	if (nTier == 4) then return true; end
	if (self.SKILL_ROLE[nId]) then return nTier >= 2; end   -- chiêu đã chỉ rõ: 5x luôn dùng ngay khi hồi xong
	return nTier >= 2 and self:HasCd(nId, bRiding);
end

-- Khoảng cách thi triển (giây) của chiêu; 0 = không có hồi chiêu
local function SkillInterval(nId, bRiding)
	if (not KFightSkill) then return 0; end
	local bOk, tbInfo = pcall(KFightSkill.GetSkillInfo, nId, 1);
	if (not bOk or type(tbInfo) ~= "table") then return 0; end
	local nFrames = tbInfo.nMinTimePerCast or 0;
	if (nFrames <= 0) then
		return IsRightOnly(nId) and tbXe.RIGHT_GAP or 0;
	end
	if (bRiding and (tbInfo.nMinTimePerCastOnHorse or 0) > 0 and tbInfo.nHorseLimited ~= 1) then
		nFrames = tbInfo.nMinTimePerCastOnHorse;
	end
	if (KFightSkill.GetDecreaseSkillCastTime) then
		local bOk2, nDec = pcall(KFightSkill.GetDecreaseSkillCastTime, nId);
		if (bOk2 and type(nDec) == "number") then nFrames = math.max(0, nFrames - nDec); end
	end
	return nFrames / Env.GAME_FPS;
end
tbXe.SkillInterval = SkillInterval;

-- Đã hồi chiêu xong chưa. Trả về bHoiXong, bCoHoiChieu
-- Nhật ký game thật cho thấy hồi chiêu thật tuỳ cấp chiêu (vd. 205 cấp cao hồi ~2 giây dù dữ liệu cấp 1
-- ghi 0), còn me.CanCastSkill phản ánh đúng hồi chiêu -> lấy game làm chuẩn:
--   - chiêu có hồi chiêu (vd. Càn Khôn Đại Na Di 120 giây): game báo dùng được và đã qua CAST_LAG giây
--     từ lần ra trước (game cập nhật chậm vài khung);
--   - chiêu tay phải không hồi chiêu (bùa chú như Lệ Ma Đoạt Hồn): RIGHT_GAP giây sau lần ra trước;
--   - chiêu khác: như chiêu có hồi chiêu.
-- "Có hồi chiêu" = dữ liệu ghi có, hoặc đã thấy game khoá chiêu sau khi ra (tbHasCd).
tbXe.CAST_LAG = 0.4;   -- giây

-- Chiêu có hồi chiêu thật (dữ liệu ghi có, hoặc đã thấy game khoá sau khi ra)
function tbXe:HasCd(nId, bRiding)
	if (self.tbHasCd and self.tbHasCd[nId]) then return true; end
	local nInt = SkillInterval(nId, bRiding);
	if (IsRightOnly(nId) and nInt == self.RIGHT_GAP) then return false; end   -- RIGHT_GAP là số plugin tự đặt
	return nInt > 0;
end

function tbXe:CooledDown(nId, bRiding)
	local nLast = self.tbLastCast and self.tbLastCast[nId];
	local nSince = nLast and (NowSec() - nLast) or 1000;
	local bHasCd = self:HasCd(nId, bRiding);
	if (IsRightOnly(nId) and not bHasCd) then
		return (me.CanCastSkill(nId) == 1 and nSince >= self.RIGHT_GAP), true;
	end
	return (me.CanCastSkill(nId) == 1 and nSince >= self.CAST_LAG), bHasCd;
end

-- Ghi nhận chiêu có hồi chiêu thật: vừa ra xong mà game khoá chiêu
function tbXe:LearnCooldown()
	if (not self.tbLastCast) then return; end
	local nNow = NowSec();
	self.tbHasCd = self.tbHasCd or {};
	self.tbCdLocked = self.tbCdLocked or {};
	self.tbCdLen = self.tbCdLen or {};
	for nId, nAt in pairs(self.tbLastCast) do
		local bLocked = (me.CanCastSkill(nId) ~= 1);
		if (not self.tbHasCd[nId] and nNow - nAt >= self.CAST_LAG and nNow - nAt < 3 and bLocked) then
			self.tbHasCd[nId] = true;
			self:Log("HOC chieu=" .. nId .. " co hoi chieu");
		end
		-- đo hồi chiêu thật: từ lần ra tới lúc game cho dùng lại
		if (bLocked and nNow - nAt >= self.CAST_LAG) then
			self.tbCdLocked[nId] = nAt;
		elseif (not bLocked and self.tbCdLocked[nId] == nAt) then
			self.tbCdLocked[nId] = nil;
			local nLen = nNow - nAt;
			local nOld = self.tbCdLen[nId];
			if (not nOld or math.abs(nOld - nLen) > 0.5) then
				self:Log(string.format("HOC chieu=%d hoi chieu that %.1fs", nId, nLen));
			end
			self.tbCdLen[nId] = nLen;
		end
	end
end

-- Độ dài hồi chiêu dùng để xếp ưu tiên: hồi chiêu đo được trong game, không thì theo dữ liệu chiêu
function tbXe:CdLength(nId, bRiding)
	return math.max((self.tbCdLen and self.tbCdLen[nId]) or 0, SkillInterval(nId, bRiding));
end

function tbXe:ResetRotation()
	self.nRotStep = 1;
	self.nRotPending = nil;
	self.tbPend = nil;
end

function tbXe:PickFromRotation(fnUsable, bRiding)
	local tbList = self:AttackSkillList();
	if (NowSec() - (self.nLastFightTime or -1000) > self.ROT_RESET) then
		self:ResetRotation();
	end
	self.nRotPending = nil;
	self:LearnCooldown();
	-- Thứ tự ưu tiên: bùa chú -> chiêu 9x -> chiêu 5x -> chiêu nhập môn.
	--   Bùa chú / 9x / 5x (có hồi chiêu): hồi xong là dùng ngay; cùng hạng thì hồi chiêu dài hơn trước,
	--     rồi chiêu lâu chưa ra hơn, rồi thứ tự trong danh sách.
	--   Chiêu nhập môn (và chiêu không có hồi chiêu): chỉ lấp chỗ trống khi các chiêu trên đang hồi;
	--     có nhiều chiêu lấp chỗ thì xoay vòng (chiêu lâu chưa ra nhất trước).
	local nTop, nTopTier, nTopLen, nTopAt = nil, nil, nil, nil;
	local nFill, nFillAt = nil, nil;
	for _, nId in ipairs(tbList) do
		if (fnUsable(nId) and self:CooledDown(nId, bRiding)) then
			local nLast = (self.tbLastCast and self.tbLastCast[nId]) or -1000;
			if (self:IsPriority(nId, bRiding)) then
				local nTier, nLen = self:SkillTier(nId), self:CdLength(nId, bRiding);
				local bBetter = (not nTop) or nTier > nTopTier
					or (nTier == nTopTier and (nLen > nTopLen + 0.05
						or (math.abs(nLen - nTopLen) <= 0.05 and nLast < nTopAt)));
				if (bBetter) then nTop, nTopTier, nTopLen, nTopAt = nId, nTier, nLen, nLast; end
			elseif (not nFill or nLast < nFillAt) then
				nFill, nFillAt = nId, nLast;
			end
		end
	end
	-- không có chiêu nào dùng được (mọi chiêu đang hồi): không làm gì, chờ chiêu hồi xong
	return nTop or nFill;
end

-- Số chiêu lấp chỗ trong danh sách (>= 2 thì phải chờ thấy chiêu ra thật mới đổi chiêu, để xoay vòng đủ)
function tbXe:FillerCount(bRiding)
	local n = 0;
	for _, nId in ipairs(self:AttackSkillList()) do
		if (not self:IsPriority(nId, bRiding)) then n = n + 1; end
	end
	return n;
end

----------------------------------------------------------------------
-- Xác nhận đã ra chiêu thật (lệnh đánh gửi lúc nhân vật đang dở động tác chiêu trước sẽ bị game bỏ qua).
-- Sau khi ra lệnh, chiêu được giữ "chờ" cho tới khi:
--   - CanCastSkill của chiêu chuyển sang 0 (bắt đầu hồi chiêu), hoặc
--   - nhân vật vào động tác ra chiêu (nDoing = thi pháp / tấn công);
-- chưa xác nhận thì lần sau ra lệnh lại đúng chiêu đó. Mục tiêu đã trong tầm mà quá CONFIRM_TIMEOUT
-- vẫn không xác nhận được thì coi như đã ra để không bị kẹt.
----------------------------------------------------------------------
tbXe.CONFIRM_TIMEOUT = 2.0;   -- giây
tbXe.NOCD_HOLD       = 1.0;   -- giây: chiêu không hồi chiêu giữ ngần này mà đang ra chiêu thì coi là đã ra
local CASTING_DOING = { [5] = true, [6] = true, [7] = true, [17] = true, [18] = true, [19] = true };

-- Nhân vật đang trong động tác ra chiêu? (nil nếu game không cho biết)
function tbXe:IsCasting()
	local bOk, nDoing = pcall(function() return me.GetNpc().nDoing; end);
	if (not bOk or type(nDoing) ~= "number") then return nil; end
	return CASTING_DOING[nDoing] == true;
end

-- Mục tiêu đã trong tầm của chiêu chưa (không biết vị trí thì coi như trong tầm)
function tbXe:TargetInRange(nId, nTarget)
	if (not nTarget or nTarget <= 0 or not KNpc.GetByIndex) then return true; end
	local bOk, bIn = pcall(function()
		local pNpc = KNpc.GetByIndex(nTarget);
		if (not pNpc) then return true; end
		local nX, nY = me.GetNpc().GetMpsPos();
		local nTX, nTY = pNpc.GetMpsPos();
		local nR = self:SkillRange(nId) + 64;
		return (nX - nTX) ^ 2 + (nY - nTY) ^ 2 <= nR * nR;
	end);
	return (not bOk) or bIn;
end

-- Chiêu không hồi chiêu đánh liên tục cùng một mục tiêu: chỉ ghi nhật ký 3 giây một lần (tránh dồn nhật ký)
function tbXe:LogRepeatOk(szKind, nId, nTarget)
	self.tbLogRepeat = self.tbLogRepeat or {};
	local t = self.tbLogRepeat[szKind];
	local nNow = NowSec();
	if (t and t[1] == nId and t[2] == nTarget and nNow - t[3] < 3 and not self:HasCd(nId)) then
		return false;
	end
	self.tbLogRepeat[szKind] = { nId, nTarget, nNow };
	return true;
end

function tbXe:ConfirmCast(nId, nCastAt)
	local nNow = NowSec();
	if (self:LogRepeatOk("XACNHAN", nId, (self.tbPend and self.tbPend.nTarget))) then
		self:Log("XAC NHAN da ra chieu=" .. tostring(nId));
	end
	self.tbLastCast = self.tbLastCast or {};
	self.tbLastCast[nId] = nCastAt or nNow;
	self.nLastFightTime = nNow;
	if (self.nRotPending == nId) then
		self.nRotStep = (self.nRotStep or 1) + 1;
		self.nRotPending = nil;
	end
	self.tbPend = nil;
	self.bCastFree = true;   -- đặt chiêu kế ngay (game tự ra chiêu đó khi xong động tác chiêu này)
end

-- Vừa ra lệnh chiêu nId vào nTarget. bReady / bIdle: trạng thái đo TRƯỚC khi ra lệnh
-- (game có thể ra chiêu ngay trong lệnh, đo sau sẽ không thấy thay đổi để xác nhận)
function tbXe:NoteCast(nId, nTarget, bReady, bIdle)
	if (not nId) then return; end
	if (bReady == nil) then bReady = (me.CanCastSkill(nId) == 1); end
	if (bIdle == nil) then bIdle = (self:IsCasting() ~= true); end
	local p = self.tbPend;
	if (p and p.nId == nId) then
		p.nTarget = nTarget;
		p.nAt = NowSec();
		p.bWasReady = p.bWasReady or bReady;
		p.bSawIdle = p.bSawIdle or bIdle;
		return;
	end
	self.tbPend = { nId = nId, nTarget = nTarget, nAt = NowSec(), nFirst = NowSec(), bWasReady = bReady, bSawIdle = bIdle };
	self.bCastFree = false;
	self.nLastFightTime = NowSec();
	-- chiêu không có hồi chiêu: game tự đánh liên tục bằng chiêu đang chọn, không cần chờ xác nhận
	-- (để lượt sau đổi ngay sang chiêu hồi chiêu vừa hồi xong). Lượt đầu vẫn chờ để đi đúng thứ tự danh sách.
	-- Có từ 2 chiêu lấp chỗ trở lên thì chờ thấy ra thật (động tác ra chiêu) mới đổi, để chiêu nào cũng ra.
	if (self.nRotPending ~= nId and SkillInterval(nId, self:IsRiding()) <= 0
		and not (self.tbHasCd and self.tbHasCd[nId]) and self:FillerCount(self:IsRiding()) <= 1) then
		self:ConfirmCast(nId);
	end
end

-- Ra lệnh đánh nTarget bằng chiêu nSkill và ghi nhận chờ xác nhận.
-- Làm như Tự động đánh (Ctrl+F): chỉ đặt chiêu đang dùng + mục tiêu, để game tự chạy tới và ra chiêu
-- (game xử lý đúng mọi loại chiêu; lệnh DoAttack trực tiếp không ra được một số chiêu).
function tbXe:IssueAttack(nSkill, nTarget)
	self:EndRightWatch(nSkill);
	local bReady = (me.CanCastSkill(nSkill) == 1);
	local bIdle = (self:IsCasting() ~= true);
	local nDoing;
	pcall(function() nDoing = me.GetNpc().nDoing; end);
	if (self:LogRepeatOk("DANH", nSkill, nTarget)) then
		local szTName = "?";
		pcall(function() local p = KNpc.GetByIndex(nTarget); szTName = tostring(p and p.szName); end);
		self:Log(string.format("DANH chieu=%d muc_tieu=%s ten=%s tay_phai=%s cach=%s san_sang=%s ranh=%s nDoing=%s ngua=%s",
			nSkill, tostring(nTarget), szTName, tostring(IsRightOnly(nSkill)), self:RightMode(nSkill),
			tostring(bReady), tostring(bIdle), tostring(nDoing), tostring(self:IsRiding())));
	end
	if (IsRightOnly(nSkill) and self:RightMode(nSkill) == "active") then
		-- cách của Ctrl+F (vd. Càn Khôn Đại Na Di nằm trong danh sách chiêu đánh của Ctrl+F)
		AutoAi.SetActiveSkill(nSkill, self:SkillRange(nSkill));
		AutoAi.SetTargetIndex(nTarget);
		self.nLastIssued = nil;   -- xong chiêu này thì lượt sau đặt lại chiêu đánh
		self:WatchRightCast(nSkill, nTarget, bIdle);
	elseif (IsRightOnly(nSkill)) then
		-- chiêu tay phải (bùa chú...): game đang tự đánh liên tục thì lệnh chen giữa động tác bị bỏ,
		-- nên tạm thả mục tiêu cho xong động tác rồi mới ra lệnh DoAttack
		self.nLastIssued = nil;   -- xong chiêu này thì lượt sau đặt lại chiêu đánh + mục tiêu
		if (not bIdle) then
			AutoAi.SetTargetIndex(0);
			return;
		end
		AutoAi.DoAttack(nSkill, nTarget);
		self:WatchRightCast(nSkill, nTarget, bIdle);
	else
		AutoAi.SetActiveSkill(nSkill, self:SkillRange(nSkill));
		AutoAi.SetTargetIndex(nTarget);
		self.nLastIssued = nSkill;
	end
	self:NoteCast(nSkill, nTarget, bReady, bIdle);
	-- như Ctrl+F: thiếu mana cho chiêu thì uống bình mana
	local bOk, nCost = pcall(AutoAi.GetSkillCostMana, nSkill);
	if (bOk and type(nCost) == "number" and nCost > me.nCurMana
		and NowSec() - (self.nLastPotion or 0) >= self.POTION_GAP) then
		self.nLastPotion = NowSec();
		AutoAi.Eat(2);
	end
end

----------------------------------------------------------------------
-- Chiêu tay phải: có 2 cách ra chiêu, chiêu nào game nhận cách nào thì plugin tự dò
--   "do"    : lệnh DoAttack trực tiếp (mặc định)
--   "active": đặt làm chiêu đang dùng + mục tiêu như Ctrl+F
-- Ra lệnh mà mục tiêu đã trong tầm quá RIGHT_TRY giây vẫn không thấy ra chiêu (không vào động tác,
-- không tốn mana) thì đổi sang cách kia và báo lên kênh chat.
----------------------------------------------------------------------
tbXe.RIGHT_TRY = 2.0;   -- giây

function tbXe:RightMode(nId)
	self.tbRightMode = self.tbRightMode or {};
	return self.tbRightMode[nId] or "do";
end

function tbXe:WatchRightCast(nId, nTarget, bIdle)
	local w = self.tbRightWatch;
	if (w and w.nId == nId) then
		w.nTarget = nTarget;
		return;
	end
	local bOk, nCost = pcall(AutoAi.GetSkillCostMana, nId);
	self.tbRightWatch = { nId = nId, nTarget = nTarget, nAt = NowSec(), nStart = NowSec(),
		bIdle = bIdle, nMana = me.nCurMana, nCost = (bOk and type(nCost) == "number") and nCost or 0,
		szMode = self:RightMode(nId) };
end

function tbXe:CheckRightCast()
	local w = self.tbRightWatch;
	if (not w) then return; end
	local nNow = NowSec();
	local bCasting = (self:IsCasting() == true);
	local bManaUsed = (w.nCost > 0 and me.nCurMana <= w.nMana - math.max(1, w.nCost / 2));
	local bOk;
	if (self:HasCd(w.nId)) then
		-- chiêu có hồi chiêu: chỉ tin khi game bắt đầu khoá chiêu (động tác có thể là của chiêu khác,
		-- nhật ký game thật từng thấy "đã ra" nhưng game vẫn cho dùng chiêu = chưa ra)
		bOk = (me.CanCastSkill(w.nId) ~= 1);
	else
		bOk = (w.bIdle and bCasting) or bManaUsed;
	end
	if (bOk) then
		self.tbRightOK = self.tbRightOK or {};
		if (not self.tbRightOK[w.nId] and (self.tbRightFail or {})[w.nId]) then
			self:Info(SkillName(w.nId) .. ": đã ra chiêu được bằng cách khác, dùng cách này từ giờ.");
		end
		self.tbRightOK[w.nId] = w.szMode;
		self.tbRightWatch = nil;
		self:Log(string.format("TAY PHAI chieu=%d cach=%s: DA RA (dong tac=%s, mana %d->%d)",
			w.nId, w.szMode, tostring(bCasting), w.nMana, me.nCurMana));
		return;
	end
	if (not bCasting) then w.bIdle = true; end
	if (nNow - w.nStart > 8) then self.tbRightWatch = nil; return; end   -- đổi mục tiêu / hết quái
	if (not self:TargetInRange(w.nId, w.nTarget)) then w.nAt = nNow; return; end   -- còn đang chạy tới
	if (nNow - w.nAt < self.RIGHT_TRY) then return; end
	self:RightCastFailed(w);
end

-- Sắp ra lệnh chiêu khác: thôi theo dõi chiêu tay phải (động tác chiêu khác không được tính là nó ra).
-- Đã đứng trong tầm đủ lâu mà chưa thấy ra thì tính là không ra được.
function tbXe:EndRightWatch(nNextSkill)
	local w = self.tbRightWatch;
	if (not w or w.nId == nNextSkill) then return; end
	self:CheckRightCast();
	w = self.tbRightWatch;
	if (not w) then return; end
	if (NowSec() - w.nAt >= self.RIGHT_TRY * 0.75) then
		self:RightCastFailed(w);
	else
		self.tbRightWatch = nil;
	end
end

function tbXe:RightCastFailed(w)
	self.tbRightWatch = nil;
	self:Log(string.format("TAY PHAI chieu=%d cach=%s: KHONG RA (mana %d->%d)", w.nId, w.szMode, w.nMana, me.nCurMana));
	if (self.tbRightOK and self.tbRightOK[w.nId] == w.szMode) then return; end   -- cách này từng ra được
	self.tbRightFail = self.tbRightFail or {};
	self.tbRightFail[w.nId] = (self.tbRightFail[w.nId] or 0) + 1;
	local szNew = (w.szMode == "active") and "do" or "active";
	self.tbRightMode[w.nId] = szNew;
	if (self.tbRightFail[w.nId] == 1) then
		self:Info(SkillName(w.nId) .. ": game không ra chiêu, thử cách ra chiêu khác.");
	elseif (self.tbRightFail[w.nId] == 2) then
		self:Info(SkillName(w.nId) .. ": cả 2 cách đều chưa thấy ra chiêu, vẫn thử tiếp.");
	end
end

-- Chiêu tay phải không có hồi chiêu nên lúc nào cũng phải dùng được; game báo không dùng được lâu thì báo 1 lần
function tbXe:CheckRightReady()
	if (not self:HasSkillList()) then return; end
	local nNow = NowSec();
	self.tbNotReady = self.tbNotReady or {};
	self.tbNotReadySaid = self.tbNotReadySaid or {};
	for _, nId in ipairs(self:AttackSkillList()) do
		-- chỉ xét chiêu tay phải không có hồi chiêu (chiêu có hồi chiêu bị khoá lúc đang hồi là bình thường)
		if (IsRightOnly(nId) and not self:HasCd(nId) and me.CanCastSkill(nId) ~= 1) then
			self.tbNotReady[nId] = self.tbNotReady[nId] or nNow;
			if (nNow - self.tbNotReady[nId] > 3 and not self.tbNotReadySaid[nId]) then
				self.tbNotReadySaid[nId] = true;
				self:Info(SkillName(nId) .. ": game không cho dùng chiêu này, tạm bỏ qua.");
			end
		else
			self.tbNotReady[nId] = nil;
		end
	end
end

-- Kiểm tra chiêu đang chờ. Trả về true nếu vừa xác nhận xong (có thể ra chiêu kế ngay).
function tbXe:CheckPending()
	pcall(self.CheckRightCast, self);
	pcall(self.CheckRightReady, self);
	local p = self.tbPend;
	if (not p) then return false; end
	local nNow = NowSec();
	local bCasting = (self:IsCasting() == true);
	-- vào động tác ra chiêu chỉ tính khi trước đó đã thấy nhân vật rảnh (tránh nhầm động tác chiêu trước)
	if (p.bWasReady and me.CanCastSkill(p.nId) ~= 1) then
		self:ConfirmCast(p.nId, p.nAt);   -- bắt đầu hồi chiêu: chiêu đã ra từ lần ra lệnh gần nhất
		return true;
	end
	if (bCasting and p.bSawIdle and not (IsRightOnly(p.nId) and self:HasCd(p.nId))) then
		self:ConfirmCast(p.nId);
		return true;
	end
	-- chiêu không hồi chiêu: game đánh liên tục không nghỉ nên không thấy "rảnh rồi ra chiêu";
	-- đã đặt làm chiêu đang dùng quá NOCD_HOLD giây (dài hơn 1 động tác) mà nhân vật đang ra chiêu = đã ra
	if (bCasting and nNow - (p.nFirst or p.nAt) >= self.NOCD_HOLD and not self:HasCd(p.nId) and not IsRightOnly(p.nId)) then
		self:ConfirmCast(p.nId);
		return true;
	end
	if (not bCasting) then p.bSawIdle = true; end
	if (self:TargetInRange(p.nId, p.nTarget)) then
		p.nInRangeAt = p.nInRangeAt or nNow;
		if (nNow - p.nInRangeAt >= self.CONFIRM_TIMEOUT) then
			self:ConfirmCast(p.nId);
			return true;
		end
	else
		p.nInRangeAt = nil;   -- còn đang chạy tới
	end
	self.nLastFightTime = nNow;
	return false;
end

-- Chiêu dùng lúc này: chiêu đang chờ xác nhận (nếu còn dùng được), không thì chọn chiêu mới
function tbXe:NextAttackSkill()
	local p = self.tbPend;
	if (p and SkillReady(p.nId) and not (self:IsRiding() and SkillNeedsFoot(p.nId))) then
		-- chiêu đang chờ là chiêu lấp chỗ (nhập môn / không hồi chiêu): bùa, 9x, 5x vừa hồi xong thì đổi ngay
		if (not self:IsPriority(p.nId, self:IsRiding())) then
			local nNew = self:PickAttackSkill();
			if (nNew and nNew ~= p.nId and self:IsPriority(nNew, self:IsRiding())) then
				self.tbPend = nil;
				return nNew;
			end
		end
		return p.nId;
	end
	self.tbPend = nil;
	return self:PickAttackSkill();
end

-- Chiêu đánh. Đang cưỡi ngựa thì bỏ qua chiêu phải xuống ngựa; nếu chỉ còn chiêu loại đó thì xuống ngựa.
function tbXe:PickAttackSkill()
	local bRiding = self:IsRiding();
	local bFootOnly = false;
	local function fnUsable(nId)
		if (not SkillReady(nId)) then return false; end
		if (bRiding and SkillNeedsFoot(nId)) then
			bFootOnly = true;
			return false;
		end
		return true;
	end
	local nPick;
	if (self:HasSkillList()) then
		nPick = self:PickFromRotation(fnUsable, bRiding);
	else
		for _, nId in ipairs(self:AttackSkillList()) do
			if (fnUsable(nId)) then nPick = nId; break; end
		end
	end
	if (not nPick and bRiding and bFootOnly) then
		self:SwitchHorse();   -- không có chiêu nào dùng trên ngựa: xuống ngựa để đánh
	end
	return nPick;
end

-- Cho nhật ký: trạng thái từng chiêu trong danh sách
function tbXe:SkillStateText()
	local bRiding = self:IsRiding();
	local tb = {};
	for _, nId in ipairs(self:AttackSkillList()) do
		local bCd, bHasCd = self:CooledDown(nId, bRiding);
		table.insert(tb, string.format("%d:game=%s hoi=%s co_hoi=%s du_lieu=%.1fs do_duoc=%s %s", nId, tostring(me.CanCastSkill(nId)),
			bCd and "xong" or "chua", tostring(bHasCd), SkillInterval(nId, bRiding),
			(self.tbCdLen and self.tbCdLen[nId]) and string.format("%.1fs", self.tbCdLen[nId]) or "-",
			(bRiding and SkillNeedsFoot(nId)) and "can_xuong_ngua" or ""));
	end
	return table.concat(tb, ", ") .. " ngua=" .. tostring(bRiding);
end

-- Ghi lại mục tiêu mà Tự động đánh (Ctrl+F) đặt cho game (game không có hàm đọc lại mục tiêu)
function tbXe:HookTargetIndex()
	if (type(AutoAi.SetTargetIndex) ~= "function" or AutoAi.SetTargetIndex == self.fnMySetTarget) then return; end
	self.fnOrigSetTarget = AutoAi.SetTargetIndex;
	self.fnMySetTarget = function(nIndex, ...)
		tbXe.nAiTarget = tonumber(nIndex);
		return tbXe.fnOrigSetTarget(nIndex, ...);
	end
	AutoAi.SetTargetIndex = self.fnMySetTarget;
end

----------------------------------------------------------------------
-- Quái phản đòn: không đánh
--   1) quái có chiêu phản đòn (setting\fightskill\skill.txt):
--      765 "npc phản đòn quang hoàn", 1104 "La Hán Trận" (xoyo_rebound), 1607 "Di Hoa Tiếp Mộc" (npc_rebound2)
--   2) tên quái do người chơi tự ghi trong \user\KTKeoXe\quai_phan_don.txt (mỗi dòng một tên, dòng # là ghi chú)
----------------------------------------------------------------------
--   thêm: 1674 "Đảo Hiệp Khách_Phản đòn" (xiakedao_rebound), 673/674 "boss cường hoá phản đòn"
--   (boss_highreturn / _child: boss tự bật, phản đòn 300-500% trong 15-30 giây -> chỉ né lúc đang bật)
tbXe.REFLECT_SKILLS = { 765, 1104, 1607, 1674, 673, 674 };
tbXe.REFLECT_FILE   = "\\user\\KTKeoXe\\quai_phan_don.txt";

function tbXe:ReflectNames()
	local nNow = GetTime();
	if (self.tbReflectNames and nNow - (self.nReflectLoad or 0) < 30) then
		return self.tbReflectNames;
	end
	self.nReflectLoad = nNow;
	self.tbReflectNames = {};
	local szData = KFile.ReadTxtFile(self.REFLECT_FILE);
	if (szData) then
		for szLine in string.gmatch(szData .. "\n", "([^\r\n]*)\r?\n") do
			local szName = string.gsub(szLine, "^%s*(.-)%s*$", "%1");
			if (szName ~= "" and string.sub(szName, 1, 1) ~= "#") then
				self.tbReflectNames[szName] = true;
			end
		end
	end
	return self.tbReflectNames;
end

function tbXe:IsReflectNpc(pNpc)
	for _, nSkill in ipairs(self.REFLECT_SKILLS) do
		local bOk, nLevel = pcall(pNpc.GetFightSkillLevel, nSkill);
		if (bOk and type(nLevel) == "number" and nLevel > 0) then
			return true, "có chiêu phản đòn " .. nSkill;
		end
		-- trạng thái phản đòn đang bật trên quái (client hiện chỉ có GetSkillState cho nhân vật mình, nên thường không có hàm này)
		if (pNpc.GetSkillState) then
			local bOk2, nLv2 = pcall(pNpc.GetSkillState, nSkill);
			if (bOk2 and type(nLv2) == "number" and nLv2 > 0) then
				return true, "đang bật trạng thái phản đòn " .. nSkill, true;
			end
		end
	end
	if (pNpc.szName and self:ReflectNames()[pNpc.szName]) then
		return true, "có trong quai_phan_don.txt";
	end
	return false;
end

-- Báo 1 lần cho mỗi tên quái bị bỏ qua
function tbXe:NoteReflect(pNpc, szWhy)
	self.tbReflectSeen = self.tbReflectSeen or {};
	local szName = pNpc.szName or ("#" .. tostring(pNpc.nIndex));
	if (not self.tbReflectSeen[szName]) then
		self.tbReflectSeen[szName] = true;
		self:Info("Bỏ qua quái phản đòn: " .. szName .. " (" .. szWhy .. ").");
	end
end

-- Quái đánh được gần điểm (nCX, nCY) nhất trong bán kính nRadius; ưu tiên giữ nKeep nếu còn hợp lệ.
-- Bỏ qua quái phản đòn. Trả về: chỉ số quái, x, y (điểm ảnh)
-- Người chơi (nKind 1) cũng được đánh khi game cho đánh (đang bật PK / chiến trường), trừ bản thân và
-- người cùng tổ đội; có người chơi đánh được thì ưu tiên người chơi trước quái.
function tbXe:TeamNames()
	local tbNames = {};
	local bOk, _, tbList = pcall(me.GetTeamInfo);
	if (bOk and type(tbList) == "table") then
		for _, tbM in ipairs(tbList) do
			if (tbM.szName) then tbNames[tbM.szName] = true; end
		end
	end
	return tbNames;
end

----------------------------------------------------------------------
-- Đánh theo đội trưởng: mỗi tài khoản ghi mục tiêu mình đang đánh ra
-- \user\KTKeoXe\muc_tieu_<tên>.txt (dwId, tên, toạ độ, giờ); đội viên đọc file của đội trưởng.
----------------------------------------------------------------------
tbXe.TARGET_PUB   = 0.5;   -- giây giữa hai lần ghi (khi mục tiêu không đổi: 1 giây)
tbXe.TARGET_STALE = 3;     -- file cũ hơn số giây này coi như đội trưởng không đánh gì
tbXe.TARGET_NEAR  = 160;   -- khớp theo tên + toạ độ (khi không có dwId): lệch tối đa (điểm ảnh)

local function WallSec()
	if (os and os.time) then return os.time(); end
	return GetTime();
end

function tbXe:TargetFile(szName)
	return "\\user\\KTKeoXe\\muc_tieu_" .. (szName or "") .. ".txt";
end

-- Mục tiêu hiện tại của tài khoản này (để đội viên đánh theo)
function tbXe:CurrentTarget()
	local nT = self.nSelfTarget or self.nManualTarget;
	if (not nT and me.nAutoFightState == 1) then nT = self.nAiTarget; end
	local pT = nT and KNpc.GetByIndex(nT);
	if (not pT) then
		local bOk, pSel = pcall(me.GetSelectNpc);
		if (bOk) then pT = pSel; end
	end
	if (not pT or (pT.nKind ~= 0 and pT.nKind ~= 1)) then return nil; end
	if (pT.nIndex == me.GetNpc().nIndex) then return nil; end
	if (pT.nCurLife and pT.nCurLife <= 0) then return nil; end
	return pT;
end

function tbXe:PublishTarget()
	local nNow = NowSec();
	if (nNow - (self.nPubAt or -100) < self.TARGET_PUB) then return; end
	local pT = self:CurrentTarget();
	local szLine = "0";
	if (pT) then
		local nX, nY = pT.GetMpsPos();
		local bOk, nId = pcall(function() return pT.dwId end);
		szLine = string.format("%s\t%s\t%d\t%d", tostring(bOk and nId or 0), tostring(pT.szName or ""), nX or 0, nY or 0);
	end
	if (szLine == self.szPubLine and nNow - (self.nPubAt or -100) < 1) then return; end
	self.nPubAt = nNow;
	self.szPubLine = szLine;
	KFile.WriteFile(self:TargetFile(me.szName), szLine .. "\t" .. WallSec() .. "\n");
end

-- Tên đội trưởng (người đứng đầu danh sách tổ đội); nil nếu không có đội hoặc mình là đội trưởng
function tbXe:CaptainName()
	local bOk, _, tbList = pcall(me.GetTeamInfo);
	if (not bOk or type(tbList) ~= "table" or not tbList[1]) then return nil; end
	local szCap = tbList[1].szName;
	if (not szCap or szCap == me.szName) then return nil; end
	return szCap;
end

-- Đọc mục tiêu đội trưởng: trả về { nId, szName, nX, nY } hoặc nil
function tbXe:ReadCaptainTarget()
	local szCap = self:CaptainName();
	if (not szCap) then return nil; end
	local nNow = NowSec();
	if (self.szCapCacheName == szCap and nNow - (self.nCapCacheAt or -100) < 0.4) then
		return self.tbCapCache;
	end
	self.szCapCacheName, self.nCapCacheAt, self.tbCapCache = szCap, nNow, nil;
	local szData = KFile.ReadTxtFile(self:TargetFile(szCap));
	if (not szData) then return nil; end
	local szId, szName, szX, szY, szT = string.match(szData, "^([^\t\r\n]*)\t([^\t\r\n]*)\t(%-?%d+)\t(%-?%d+)\t(%d+)");
	if (not szId) then return nil; end
	if (math.abs(WallSec() - tonumber(szT)) > self.TARGET_STALE) then return nil; end
	self.tbCapCache = { nId = tonumber(szId) or 0, szName = szName, nX = tonumber(szX), nY = tonumber(szY), szCap = szCap };
	return self.tbCapCache;
end

-- Tìm mục tiêu đội trưởng trong danh sách quanh mình; trả về chỉ số, x, y
function tbXe:FindCaptainTarget(tbAround)
	local tbCap = self:ReadCaptainTarget();
	if (not tbCap) then return nil; end
	local pBest, nBestD = nil, nil;
	for _, pNpc in ipairs(tbAround) do
		local bOk, nId = pcall(function() return pNpc.dwId end);
		if (bOk and nId and tbCap.nId ~= 0 and nId == tbCap.nId) then
			pBest = pNpc;
			break;
		end
		if (pNpc.szName == tbCap.szName) then
			local nX, nY = pNpc.GetMpsPos();
			local nD = (nX - tbCap.nX) ^ 2 + (nY - tbCap.nY) ^ 2;
			if (nD <= self.TARGET_NEAR ^ 2 and (not nBestD or nD < nBestD)) then pBest, nBestD = pNpc, nD; end
		end
	end
	if (not pBest or AutoAi.AiTargetCanAttack(pBest.nIndex) ~= 1) then return nil; end
	if (pBest.nIndex == me.GetNpc().nIndex) then return nil; end
	local nX, nY = pBest.GetMpsPos();
	if (self.nLastAssist ~= pBest.nIndex) then
		self.nLastAssist = pBest.nIndex;
		self:Log("THEO DOI TRUONG " .. tostring(tbCap.szCap) .. " muc_tieu=" .. pBest.nIndex .. " ten=" .. tostring(pBest.szName));
	end
	return pBest.nIndex, nX, nY;
end

-- Quái thường (không phải tinh anh / thủ lĩnh)?
function tbXe:IsNormalNpc(pNpc)
	local bOk, nType = pcall(pNpc.GetNpcType);
	return bOk and nType == 0;
end

-- Chọn mục tiêu theo thẻ Đối thủ. Thứ tự ưu tiên:
--   1. Đánh theo đội trưởng (mục tiêu đội trưởng, bỏ qua mọi ô dưới, kể cả quái thường)
--   2. Ưu tiên người chơi (người chơi trước quái; tắt thì so khoảng cách chung)
--   3. Bỏ quái phản đòn   4. Bỏ quái thường
function tbXe:PickTargetAround(nCX, nCY, nRadius, nKeep)
	local bNoReflect = (self.bEnNoReflect ~= 0);
	local tbAround = KNpc.GetAroundNpcList(me, 1000) or {};
	if (self.nMode == 1) then   -- ô "Đánh theo đội trưởng"
		local nA, nAX, nAY = self:FindCaptainTarget(tbAround);
		if (nA) then return nA, nAX, nAY; end
	end
	local bPlayerFirst = (self.bEnPlayer ~= 0);
	local bNoNormal = (self.bEnNoNormal == 1);
	local nR2 = nRadius * nRadius;
	local nBest, nBestD, nBX, nBY = nil, nil, nil, nil;
	local nPBest, nPBestD, nPX, nPY = nil, nil, nil, nil;
	local nKX, nKY = nil, nil;
	local nSelf = me.GetNpc().nIndex;
	local tbTeam;
	for _, pNpc in ipairs(tbAround) do
		local bOkNpc = false;
		local bPlayer = (pNpc.nKind == 1);
		if (pNpc.nKind == 0) then
			bOkNpc = true;
			if (bNoReflect) then
				local bReflect, szWhy = self:IsReflectNpc(pNpc);
				if (bReflect) then self:NoteReflect(pNpc, szWhy); end
				if (bReflect) then bOkNpc = false; end
			end
			if (bOkNpc and bNoNormal and self:IsNormalNpc(pNpc)) then bOkNpc = false; end
		elseif (bPlayer) then
			tbTeam = tbTeam or self:TeamNames();
			if (pNpc.nIndex == nSelf or pNpc.szName == me.szName or tbTeam[pNpc.szName or ""]) then
				bPlayer = false;
			end
		end
		if (bOkNpc or bPlayer) and AutoAi.AiTargetCanAttack(pNpc.nIndex) == 1 then
			local nX, nY = pNpc.GetMpsPos();
			local nD = (nX - nCX) ^ 2 + (nY - nCY) ^ 2;
			if (nD <= nR2) then
				if (nKeep and pNpc.nIndex == nKeep) then nKX, nKY = nX, nY; end
				if (bPlayer and bPlayerFirst) then
					if (not nPBestD or nD < nPBestD) then nPBest, nPBestD, nPX, nPY = pNpc.nIndex, nD, nX, nY; end
				elseif (not nBestD or nD < nBestD) then
					nBest, nBestD, nBX, nBY = pNpc.nIndex, nD, nX, nY;
				end
			end
		end
	end
	if (nPBest) then
		-- đang đánh người chơi khác mà người đó vẫn trong tầm: giữ nguyên
		if (nKX and nKeep ~= nPBest) then
			local pKeep = KNpc.GetByIndex(nKeep);
			if (pKeep and pKeep.nKind == 1) then return nKeep, nKX, nKY; end
		end
		if (self.nLastPkTarget ~= nPBest) then
			self.nLastPkTarget = nPBest;
			local pP = KNpc.GetByIndex(nPBest);
			self:Log("NGUOI CHOI muc_tieu=" .. nPBest .. " ten=" .. tostring(pP and pP.szName));
		end
		return nPBest, nPX, nPY;
	end
	if (nKX) then return nKeep, nKX, nKY; end
	return nBest, nBX, nBY;
end

function tbXe:StopManual()
	if (self.nManualTarget) then
		self.nManualTarget = nil;
		AutoAi.SetTargetIndex(0);
	end
end

----------------------------------------------------------------------
-- Tài khoản chính: "Đánh theo khoảng cách" (không theo sau ai, không dùng Ctrl+F).
-- Nhả chuột: plugin tự chọn quái trong bán kính đánh quanh mình (theo thẻ Đối thủ) và ra chiêu ở thẻ Kỹ năng.
----------------------------------------------------------------------
tbXe.SELF_TICK    = 0.15;  -- giây
tbXe.VK_LBUTTON   = 1;     -- mã phím chuột trái của Windows

-- Chuột trái đang được giữ? (GetKeyState của game: giá trị âm = đang giữ, như GetKeyState của Windows)
local function LeftMouseDown()
	if (not GetKeyState) then return false; end
	local bOk, nState = pcall(GetKeyState, tbXe.VK_LBUTTON);
	return bOk and type(nState) == "number" and nState < 0;
end

function tbXe:SetSelfFight(nOn)
	self:EnsureLoaded();
	self.bSelfFight = nOn;
	self:Save();
	if (nOn ~= 1) then self:StopSelf(); end
	if (self:Visible()) then Btn_Check(self.UIGROUP, self.BTN_SELFFIGHT, nOn); end
	self:Info((nOn == 1) and "Đánh theo khoảng cách: BẬT." or "Đánh theo khoảng cách: TẮT.");
	UiManager:OpenWindow("UI_INFOBOARD", (nOn == 1)
		and "<bclr=pink><color=white>Đánh theo khoảng cách: BẬT<color>"
		or "<bclr=blue><color=white>Đánh theo khoảng cách: TẮT<color>");
end

function tbXe:ToggleSelfFight()
	self:EnsureLoaded();
	if (self.bOn == 0) then
		self:Info("Kéo xe đang TẮT (Alt+J hoặc tích \"Bật Kéo xe\" trong Alt+K để bật).");
		return;
	end
	self:SetSelfFight((self.bSelfFight == 1) and 0 or 1);
end

-- Tắt hẳn: luôn bảo game bỏ mục tiêu (game giữ mục tiêu của lệnh đánh cũ và tự kéo nhân vật lại đánh)
function tbXe:StopSelf()
	self.bSelfEngaged = true;
	self:ReleaseSelfTarget();
	self:StopSelfCtrlF();
end

-- Bỏ mục tiêu của "Đánh theo khoảng cách" ở cả plugin lẫn game (chỉ gọi game khi plugin đã từng ra lệnh đánh)
function tbXe:ReleaseSelfTarget()
	self.nSelfTarget = nil;
	if (self.bSelfEngaged) then
		self.bSelfEngaged = false;
		self.tbPend = nil;
		pcall(AutoAi.SetTargetIndex, 0);
	end
end

----------------------------------------------------------------------
-- Tự sửa đồ bằng Kim Tê (18-1-2-1..5). Game không cho dùng Kim Tê khi đang bật Ctrl+F:
--   1. thấy trang bị đang mặc dưới REPAIR_PCT% độ bền -> nhớ Ctrl+F có đang bật không, tắt Ctrl+F;
--   2. Ctrl+F tắt hẳn -> từng món: dùng Kim Tê + RepairEquipment(món, REPAIR_ITEM)
--      (giống người chơi bấm Kim Tê rồi bấm vào món đồ, xem ui\...\itemroom.lua);
--   3. xong -> bật lại Ctrl+F nếu trước đó đang bật (theo sau tự bật lại theo vòng của nó).
-- Trong lúc sửa FightOn không làm gì. Chạy trong vòng SelfTick (luôn chạy, kể cả khi đang kéo xe).
----------------------------------------------------------------------
tbXe.REPAIR_PCT     = 50;    -- % độ bền (so với độ bền đầy của game, 1000) dưới mức này thì sửa
tbXe.REPAIR_CHECK   = 5;     -- giây giữa hai lần xem độ bền
tbXe.REPAIR_RETRY   = 60;    -- sửa rồi mà vẫn thấp (Kim Tê hết độ bền...) thì chờ ngần này giây
tbXe.REPAIR_GAP     = 0.4;   -- giây giữa hai món
tbXe.REPAIR_TIMEOUT = 12;    -- quá ngần này giây thì bỏ, bật lại Ctrl+F

function tbXe:FindJinxi()
	for nLevel = 1, 5 do
		local tbFind = me.FindItemInBags(18, 1, 2, nLevel);
		if (tbFind and tbFind[1] and tbFind[1].pItem) then
			return tbFind[1].pItem;
		end
	end
	return nil;
end

-- Danh sách trang bị đang mặc cần sửa: { {nIndex, szName, nCur, nMax}, ... }
function tbXe:EquipsToRepair()
	local nMaxFull = tonumber(Item.DUR_MAX) or 1000;
	local nLimit = nMaxFull * self.REPAIR_PCT / 100;
	local tbList = {};
	for i = 0, (Item.EQUIPPOS_NUM or 0) - 1 do
		local pItem = me.GetItem(Item.ROOM_EQUIP, i, 0);
		if (pItem and (pItem.nMaxDur or 0) > 0 and (pItem.nCurDur or -1) >= 0 and pItem.nCurDur < nLimit) then
			table.insert(tbList, { pItem.nIndex, pItem.szName, pItem.nCurDur, pItem.nMaxDur });
		end
	end
	return tbList;
end

function tbXe:EndRepair(szWhy)
	local tb = self.tbRepair;
	self.tbRepair = nil;
	pcall(UiManager.ReleaseUiState, UiManager, UiManager.UIS_ITEM_REPAIR);
	local nNow = NowSec();
	local tbLeft = self:EquipsToRepair();
	local szLeft = "";
	for _, t in ipairs(tbLeft) do
		szLeft = szLeft .. " " .. tostring(t[2]) .. "=" .. tostring(t[3]) .. "/" .. tostring(t[4]);
	end
	self.nRepairNext = nNow + ((#tbLeft > 0) and self.REPAIR_RETRY or self.REPAIR_CHECK);
	self:Log("KIM TE xong (" .. szWhy .. "), con thap:" .. ((szLeft ~= "") and szLeft or " khong")
		.. " | Ctrl+F truoc do=" .. tostring(tb and tb.bWasOn));
	if (#tbLeft == 0) then
		self:Info("Đã sửa đồ bằng Kim Tê.");
	else
		self:Info("Sửa bằng Kim Tê chưa hết (Kim Tê không đủ độ bền?), " .. self.REPAIR_RETRY .. " giây sau thử lại.");
	end
	if (tb and tb.bWasOn and self.bOn ~= 0 and me.IsDead() == 0) then
		self:FightOn();   -- trả lại Ctrl+F như trước khi sửa
	end
end

-- Trả về true khi đang sửa (SelfTick dừng phần đánh theo khoảng cách cho tới khi sửa xong)
function tbXe:RepairTick()
	local nNow = NowSec();
	local tb = self.tbRepair;
	if (not tb) then
		if (self.bRepair ~= 1 or nNow < (self.nRepairNext or 0)) then return false; end
		self.nRepairNext = nNow + self.REPAIR_CHECK;
		if (me.IsDead() == 1) then return false; end
		if (UiManager:WindowVisible(Ui.UI_SKILLPROGRESS) == 1 or UiManager:WindowVisible(Ui.UI_SAYPANEL) == 1) then
			return false;
		end
		local tbList = self:EquipsToRepair();
		if (#tbList == 0) then return false; end
		if (not self:FindJinxi()) then
			if (not self.bNoJinxiWarned) then
				self.bNoJinxiWarned = true;
				self:Info("Trang bị sắp hỏng nhưng trong túi không có Kim Tê.");
				self:Log("KIM TE: can sua " .. #tbList .. " mon nhung khong co Kim Te trong tui");
			end
			self.nRepairNext = nNow + 30;
			return false;
		end
		self.bNoJinxiWarned = nil;
		tb = { tbList = tbList, i = 0, bWasOn = (me.nAutoFightState == 1), nStart = nNow, nNextStep = nNow + 0.5 };
		self.tbRepair = tb;
		self:Log("KIM TE bat dau: " .. #tbList .. " mon duoi " .. self.REPAIR_PCT .. "% (Ctrl+F=" ..
			tostring(me.nAutoFightState) .. " -> tat de dung Kim Te)");
		if (me.nAutoFightState == 1) then
			self:FightOff();
		end
		self:ReleaseSelfTarget();   -- "Đánh theo khoảng cách" đang đánh: bỏ mục tiêu cho đứng yên mà sửa
		return true;
	end
	if (self.bOn == 0 or me.IsDead() == 1) then
		self:EndRepair("ngat giua chung");
		return false;
	end
	if (nNow - tb.nStart > self.REPAIR_TIMEOUT) then
		self:EndRepair("qua thoi gian, Ctrl+F=" .. tostring(me.nAutoFightState));
		return true;
	end
	if (me.nAutoFightState == 1) then   -- chưa tắt hẳn (vd. vòng khác vừa bật lại): tắt tiếp
		self:FightOff();
		tb.nNextStep = nNow + 0.5;
		return true;
	end
	if (nNow < tb.nNextStep) then return true; end
	tb.i = tb.i + 1;
	local t = tb.tbList[tb.i];
	if (not t) then
		self:EndRepair("da sua " .. #tb.tbList .. " mon");
		return true;
	end
	local pJinxi = self:FindJinxi();
	if (not pJinxi) then
		self:EndRepair("het Kim Te");
		return true;
	end
	me.UseItem(pJinxi);
	me.RepairEquipment(t[1], Item.REPAIR_ITEM or 3);
	self:Log("KIM TE sua " .. tostring(t[2]) .. " (" .. tostring(t[3]) .. "/" .. tostring(t[4]) .. ")");
	tb.nNextStep = nNow + self.REPAIR_GAP;
	return true;
end

function tbXe:SelfTick()
	self.nLastSelfFrame = GetFrame();
	if (not me or not me.szName or me.szName == "") then return; end
	self:EnsureLoaded();
	pcall(tbXe.CheckCfgFile, tbXe);
	if (self.bOn == 0) then
		if (self.tbRepair) then self:EndRepair("tat keo xe"); end
		self:StopSelfCtrlF();
		return;
	end
	pcall(self.PublishTarget, self);   -- cho đội viên bật "Đánh theo đội trưởng"
	local bOkRep, bRepairing = pcall(self.RepairTick, self);
	if (not bOkRep) then
		self:Log("KIM TE LOI: " .. tostring(bRepairing));
		self.tbRepair, self.nRepairNext = nil, NowSec() + self.REPAIR_RETRY;
	elseif (bRepairing) then
		return;
	end
	-- "Đánh theo khoảng cách" không dùng Ctrl+F: Ctrl+F do bản cũ của plugin bật thì tắt đi
	self:StopSelfCtrlF();
	-- chỉ cho tài khoản không đang theo sau ai (đang kéo xe thì vòng theo sau bật/tắt Ctrl+F)
	if (self.bSelfFight ~= 1 or self.bRunning == 1) then
		self:ReleaseSelfTarget();
		return;
	end
	-- người chơi tự bật Ctrl+F: để game đánh, không chen vào
	if (me.nAutoFightState == 1) then
		self:LogState("khoang cach: Ctrl+F dang bat (nguoi choi tu bat) -> khong chen vao");
		self:ReleaseSelfTarget();
		return;
	end
	if (me.IsDead() == 1) then
		self:LogState("khoang cach: da chet");
		self:ReleaseSelfTarget();
		return;
	end
	-- đang dùng vật phẩm / nói chuyện NPC: không chen vào
	if (UiManager:WindowVisible(Ui.UI_SKILLPROGRESS) == 1 or UiManager:WindowVisible(Ui.UI_SAYPANEL) == 1) then
		self:LogState("khoang cach: dang dung vat pham / noi chuyen NPC");
		return;
	end
	-- người chơi đang giữ chuột trái (di chuyển / tự thao tác): không đánh
	if (LeftMouseDown()) then
		self:LogState("khoang cach: dang giu chuot trai");
		self:ReleaseSelfTarget();
		return;
	end
	if (not self:HasSkillList()) then
		self:LogState("khoang cach: the Ky nang chua co chieu");
		if (not self.bNoSkillWarned) then
			self.bNoSkillWarned = true;
			self:Info("Đánh theo khoảng cách: thẻ Kỹ năng chưa có chiêu nào, hãy thêm chiêu đánh (Alt+K > Kỹ năng).");
		end
		return;
	end
	self.bNoSkillWarned = nil;

	-- đã nhả chuột: tự đánh quái trong bán kính đánh quanh mình bằng chiêu ở thẻ Kỹ năng
	self:ReleaseBuffTarget();
	local nNow = NowSec();
	local nX, nY = me.GetNpc().GetMpsPos();
	self:AutoPotion();
	local nTarget = self:PickTargetAround(nX, nY, self.nFight, self.nSelfTarget);
	if (not nTarget) then
		self:LogState("khoang cach: khong co quai trong ban kinh " .. tostring(self.nFight));
		self:ReleaseSelfTarget();
		if (AutoAi.PickAroundItem and nNow - (self.nLastPick or 0) >= self.PICK_GAP) then
			self.nLastPick = nNow;
			pcall(AutoAi.PickAroundItem);
		end
		return;
	end
	if (self:PrepareMount()) then
		self:LogState("khoang cach: vua len/xuong ngua");
		self.nSelfTarget = nTarget;   -- giữ mục tiêu, đánh ở tick sau
		return;
	end
	self:CheckPending();
	local nSkill = self:NextAttackSkill();
	if (not nSkill) then
		self:LogState("khoang cach: co quai nhung chieu dang hoi (" .. self:SkillStateText() .. ")");
		return;
	end
	self:LogState("khoang cach: dang danh");
	if (self.bCastFree or nSkill ~= self.nLastIssued or nTarget ~= self.nSelfTarget
		or nNow - (self.nSelfLastAttack or 0) >= self.MANUAL_GAP) then
		self.nSelfTarget = nTarget;
		self.nSelfLastAttack = nNow;
		self:IssueAttack(nSkill, nTarget);
		self.bSelfEngaged = true;
	end
end

-- Ctrl+F do bản cũ của plugin bật cho tự đánh (cờ bSelfCtrlF): tắt đi
function tbXe:StopSelfCtrlF()
	if (self.bSelfCtrlF) then
		self.bSelfCtrlF = nil;
		if (me.nAutoFightState == 1) then
			self:FightOff();
			self:Log("TU DANH tat -> tat Ctrl+F");
		end
	end
end

function tbXe:StartSelfTimer()
	if (self.nSelfTimerId) then
		pcall(Ui.tbLogic.tbTimer.Close, Ui.tbLogic.tbTimer, self.nSelfTimerId);
	end
	self.nLastSelfFrame = GetFrame();
	self.nSelfTimerId = Ui.tbLogic.tbTimer:Register(self.SELF_TICK * Env.GAME_FPS, function()
		local bOk, szErr = pcall(tbXe.SelfTick, tbXe);
		if (not bOk and tbXe.szLastSelfErr ~= tostring(szErr)) then
			tbXe.szLastSelfErr = tostring(szErr);
			tbXe:Info("Lỗi tự đánh (vẫn chạy tiếp): " .. tbXe.szLastSelfErr);
		end
	end);
end

----------------------------------------------------------------------
-- Dịch chuyển bằng phù
--   Càn khôn phù (18-1-85 / 18-1-91): server hỏi "Bạn muốn đến đồng đội nào?",
--     chọn chủ party -> bay thẳng tới cạnh (đang chiến đấu: đếm ngược 10 giây).
--   Truyền tống phù vô hạn (18-1-195 / 18-1-235): c2s UseUnlimitedTrans(nMapId),
--     chỉ bay tới bản đồ gốc (tân thủ thôn, thành thị, môn phái).
----------------------------------------------------------------------
tbXe.QKF_PARTS      = { 85, 91 };
tbXe.TTP_PARTS      = { 195, 235 };
tbXe.TTP_BASE_MAPS  = { 1, 2, 3, 4, 5, 6, 7, 8,                     -- tân thủ thôn
	23, 24, 25, 26, 27, 28, 29,                                      -- thành thị
	9, 10, 12, 14, 15, 16, 17, 18, 19, 20, 22, 224 };                -- môn phái
tbXe.TTP_SAVE_HOPS  = 2;     -- chỉ bay khi bớt được ít nhất ngần này cổng so với đi bộ
tbXe.TELE_MAX_TRIES = 3;     -- số lần thử mỗi loại phù cho cùng một bản đồ đích
tbXe.TELE_RETRY     = 20;    -- giây giữa hai lần thử
tbXe.QKF_FAR_SAME_MAP = 150; -- cùng bản đồ nhưng xa hơn mức này (ô bản đồ) cũng dùng Càn khôn phù

local function FindBagItem(tbParts)
	for _, nPart in ipairs(tbParts) do
		local tbFind = me.FindItemInBags(18, 1, nPart, 1);
		if (tbFind and tbFind[1] and tbFind[1].pItem) then
			return tbFind[1].pItem;
		end
	end
	return nil;
end

-- Số cổng phải đi bộ từ MỌI bản đồ tới nTo (một lượt tìm ngược trên transmit.txt).
-- Trả về bảng { [nMapId] = số cổng }; bản đồ không có đường thì không có trong bảng.
function tbXe:HopsToMap(nTo)
	if (not self.tbTrapsBack) then
		self.tbTrapsBack = {};   -- [bản đồ đến] = { [bản đồ đi] = true }
		local tf = KIo and KIo.OpenTabFile and KIo.OpenTabFile("\\setting\\map\\transmit.txt");
		if (tf) then
			for i = 2, tf.GetHeight() do
				local nFm, nTm = tf.GetInt(i, 1), tf.GetInt(i, 6);
				if (nFm and nTm and nFm > 0 and nTm > 0) then
					self.tbTrapsBack[nTm] = self.tbTrapsBack[nTm] or {};
					self.tbTrapsBack[nTm][nFm] = true;
				end
			end
		end
	end
	self.tbHopsCache = self.tbHopsCache or {};
	if (self.tbHopsCache[nTo]) then return self.tbHopsCache[nTo]; end
	local tbDist, tbQueue, nHead = { [nTo] = 0 }, { nTo }, 1;
	while (tbQueue[nHead]) do
		local nMap = tbQueue[nHead];
		nHead = nHead + 1;
		for nPrev in pairs(self.tbTrapsBack[nMap] or {}) do
			if (not tbDist[nPrev]) then
				tbDist[nPrev] = tbDist[nMap] + 1;
				table.insert(tbQueue, nPrev);
			end
		end
	end
	self.tbHopsCache[nTo] = tbDist;
	return tbDist;
end

-- Danh sách "Khu vực luyện công" của Truyền tống phù (setting\map\chuansongmapinfo.txt):
-- [nMapId] = { szCls = "Cấp 55", szName = "Thái Hành Cổ Kính" }
tbXe.TRAIN_CLASS = "Khu vực luyện công";
tbXe.NO_TRAIN_PAUSE = 120; -- hộp thoại thiếu mục cần chọn thì tạm bỏ qua bãi luyện bấy nhiêu giây

local function CleanText(sz)
	sz = string.gsub(sz or "", "<[^>]*>", "");
	return (string.gsub(sz, "^%s*(.-)%s*$", "%1"));
end

function tbXe:TrainMaps()
	if (self.tbTrainMaps) then return self.tbTrainMaps; end
	self.tbTrainMaps = {};
	local tf = KIo and KIo.OpenTabFile and KIo.OpenTabFile("\\setting\\map\\chuansongmapinfo.txt");
	if (tf) then
		local szPrefix = self.TRAIN_CLASS .. "\\";
		for i = 2, tf.GetHeight() do
			local szCls, szName, nMapId = tf.GetStr(i, 1), tf.GetStr(i, 2), tf.GetInt(i, 3);
			if (szCls and nMapId and nMapId > 0 and string.sub(szCls, 1, string.len(szPrefix)) == szPrefix
				and not self.tbTrainMaps[nMapId]) then
				self.tbTrainMaps[nMapId] = {
					szCls = CleanText(string.sub(szCls, string.len(szPrefix) + 1)),
					szName = CleanText(szName),
				};
			end
		end
	end
	return self.tbTrainMaps;
end

-- Có thể bay tới bãi luyện không: luôn được, trừ khi vừa thất bại (hộp thoại thiếu mục) và đang tạm dừng
function tbXe:CanFlyTraining()
	if (self.nNoTrainFlyUntil and GetTime() < self.nNoTrainFlyUntil) then return false; end
	return true;
end

function tbXe:PauseTrainFly(szWhy)
	self.nNoTrainFlyUntil = GetTime() + self.NO_TRAIN_PAUSE;
	self:Info(szWhy .. " Tạm bay tới bản đồ gốc trong " .. self.NO_TRAIN_PAUSE .. " giây.");
end

-- Đứng yên tại chỗ (di chuyển sẽ ngắt thanh dịch chuyển)
function tbXe:StandStill()
	if (me.StopAutoPath) then pcall(me.StopAutoPath, ""); end
	local _, nX, nY = me.GetWorldPos();
	pcall(AutoAi.AiAutoMoveTo, nX * 32, nY * 32);
end

-- Đếm số lần thử theo bản đồ đích; đổi đích thì đếm lại
function tbXe:TeleTries(szKind, nTargetMap)
	self.tbTele = self.tbTele or {};
	local t = self.tbTele[szKind];
	if (not t or t.nMap ~= nTargetMap) then
		t = { nMap = nTargetMap, nTries = 0, nLast = -1000 };
		self.tbTele[szKind] = t;
	end
	return t;
end

-- Thử dùng Càn khôn phù tới cạnh chủ party. Trả về true nếu vừa dùng.
function tbXe:TryQianKun(szLeader, nLeaderMap)
	if (self.bUseQKF ~= 1) then
		self.szQKFWhy = "tắt";
		return false;
	end
	if (self:BattleExits()) then
		-- Tống Kim không cho dùng Càn khôn phù (dùng chỉ phí thời gian đứng chờ hộp thoại)
		self.szQKFWhy = "không dùng được trong Tống Kim";
		return false;
	end
	local pItem = FindBagItem(self.QKF_PARTS);
	if (not pItem) then
		self.szQKFWhy = "không có";
		return false;
	end
	local t = self:TeleTries("qkf", nLeaderMap);
	local nNow = NowSec();
	if (t.nTries >= self.TELE_MAX_TRIES) then
		self.szQKFWhy = "đã thử " .. t.nTries .. " lần";
		return false;
	end
	if (nNow - t.nLast < self.TELE_RETRY) then
		self.szQKFWhy = "chờ thử lại";
		return false;
	end
	self.szQKFWhy = "đang dùng";
	t.nTries, t.nLast = t.nTries + 1, nNow;
	self:FightOff();
	self:StandStill();
	self.tbQKFPending = { szLeader = szLeader, nUntil = nNow + 6 };
	pcall(self.HookSayPanel, self);   -- plugin khác (auto đánh) có thể đã gỡ hook hộp thoại
	self.tbDialogExpect = { szWhat = "Càn khôn phù", nUntil = nNow + 5, nFrame = GetFrame() };
	me.UseItem(pItem);
	-- chờ server hỏi + đếm ngược (đang chiến đấu thì 10 giây)
	self.nTeleWaitUntil = nNow + ((me.nFightState == 1) and 13 or 4);
	self:Info("Dùng Càn khôn phù tới cạnh " .. szLeader .. ".");
	return true;
end

-- Thử dùng Truyền tống phù vô hạn bay tới điểm gần chủ party nhất:
--   bản đồ gốc (lệnh UseUnlimitedTrans) hoặc bãi trong "Khu vực luyện công" (qua hộp thoại của phù).
-- Trả về true nếu vừa dùng.
function tbXe:TryUnlimitedTrans(nMyMap, nLeaderMap)
	if (self.bUseTTP ~= 1) then
		self.szTeleWhy = "Đã tắt dùng Truyền tống phù";
		return false;
	end
	local pItem = FindBagItem(self.TTP_PARTS);
	if (not pItem) then
		self.szTeleWhy = "Không có Vô hạn truyền tống phù";
		return false;
	end
	local tbDist = self:HopsToMap(nLeaderMap);
	local nWalk = tbDist[nMyMap];

	local nBest, nBestHops, bTrain = nil, nil, false;
	for _, nBase in ipairs(self.TTP_BASE_MAPS) do
		local nHops = tbDist[nBase];
		if (nBase ~= nMyMap and nHops and (not nBestHops or nHops < nBestHops)) then
			nBest, nBestHops, bTrain = nBase, nHops, false;
		end
	end
	if (self:CanFlyTraining()) then
		for nMap in pairs(self:TrainMaps()) do
			local nHops = tbDist[nMap];
			if (nMap ~= nMyMap and nHops and (not nBestHops or nHops < nBestHops)) then
				nBest, nBestHops, bTrain = nMap, nHops, true;
			end
		end
	end
	if (not nBest) then
		self.szTeleWhy = "Không có điểm bay nào gần " .. MapName(nLeaderMap);
		return false;
	end
	-- chỉ bay khi bớt được đường: tới thẳng bản đồ chủ party thì bớt 1 cổng là đủ, còn lại phải bớt 2
	local nSave = (nBestHops == 0) and 1 or self.TTP_SAVE_HOPS;
	if (nWalk and nWalk < nBestHops + nSave) then
		self.szTeleWhy = string.format("Đi bộ %d cổng, gần hơn bay tới %s (%d cổng)",
			nWalk, MapName(nBest), nBestHops);
		return false;
	end

	local t = self:TeleTries("ttp", nLeaderMap);
	local nNow = NowSec();
	if (t.nTries >= self.TELE_MAX_TRIES) then
		self.szTeleWhy = "Đã thử Truyền tống phù " .. t.nTries .. " lần không được";
		return false;
	end
	if (nNow - t.nLast < self.TELE_RETRY) then
		self.szTeleWhy = "Chờ thử lại Truyền tống phù";
		return false;
	end

	t.nTries, t.nLast = t.nTries + 1, nNow;
	self:FightOff();
	self:StandStill();
	self.szTeleWhy = "Bay tới " .. MapName(nBest);
	if (bTrain) then
		local tbInfo = self:TrainMaps()[nBest];
		self.tbTTPNav = { nMap = nBest, szCls = tbInfo.szCls, szName = tbInfo.szName,
			nSteps = 0, nUntil = nNow + 8 };
		pcall(self.HookSayPanel, self);   -- plugin khác (auto đánh) có thể đã gỡ hook hộp thoại
		self.tbDialogExpect = { szWhat = "Truyền tống phù", nUntil = nNow + 5, nFrame = GetFrame() };
		me.UseItem(pItem);
		self.nTeleWaitUntil = nNow + 8;   -- được gia hạn theo từng bước của hộp thoại
	else
		me.CallServerScript({ "UseUnlimitedTrans", nBest });
		self.nTeleWaitUntil = nNow + ((me.nFightState == 1) and 5 or 3);
	end
	if (nBestHops == 0) then
		self:Info(string.format("Dùng Truyền tống phù bay thẳng tới %s.", MapName(nBest)));
	else
		self:Info(string.format("Dùng Truyền tống phù tới %s, còn đi bộ %d cổng tới %s.",
			MapName(nBest), nBestHops, MapName(nLeaderMap)));
	end
	return true;
end

-- Hộp thoại Truyền tống phù: lần lượt chọn "Khu vực luyện công" -> cấp -> tên bản đồ (tự bấm "Sau" khi cần)
function tbXe:OnTTPDialog(tbParam)
	local nav = self.tbTTPNav;
	if (not nav or NowSec() > nav.nUntil) then
		self.tbTTPNav = nil;
		return false;
	end
	if (not string.find(tbParam[1], "đi đâu", 1, true)) then
		return false;
	end
	local tbOpt = tbParam[2] or {};
	local function Pick(szWant)
		for i, szOpt in ipairs(tbOpt) do
			if (type(szOpt) == "string" and CleanText(szOpt) == szWant) then return i; end
		end
	end
	local nIdx, bDone = Pick(nav.szName), false;
	if (nIdx) then
		bDone = true;
	else
		nIdx = Pick(nav.szCls) or Pick(self.TRAIN_CLASS) or Pick("Sau");
	end
	nav.nSteps = nav.nSteps + 1;
	if (not nIdx or nav.nSteps > 8) then
		-- không có mục cần chọn (thường do thiếu trạng thái mở "Khu vực luyện công")
		self.tbTTPNav = nil;
		self.nTeleWaitUntil = 0;
		UiManager:CloseWindow(Ui.UI_SAYPANEL);
		self:PauseTrainFly("Truyền tống phù: không chọn được \"" .. nav.szName .. "\".");
		return true;
	end
	local nNow = NowSec();
	if (bDone) then
		self.tbTTPNav = nil;
		self.nTeleWaitUntil = nNow + ((me.nFightState == 1) and 5 or 3);
	else
		nav.nUntil = nNow + 6;
		self.nTeleWaitUntil = nNow + 6;
	end
	Ui.tbLogic.tbTimer:Register(1, function()
		Ui(Ui.UI_SAYPANEL):OnListSel("LstSelectArray", nIdx);
		return 0;
	end);
	return true;
end

-- Các hộp thoại do plugin mở: Truyền tống phù (chọn bản đồ) và Càn khôn phù (chọn chủ party)
function tbXe:OnSayOpen(tbParam)
	if (type(tbParam) ~= "table" or type(tbParam[1]) ~= "string") then return; end
	-- hook có thể bị gắn chồng 2 lớp (plugin khác gỡ rồi mình gắn lại): mỗi hộp thoại chỉ xử lý 1 lần
	if (tbParam.bKTKeoXeSeen) then return; end
	tbParam.bKTKeoXeSeen = true;
	self.nLastSayFrame = GetFrame and GetFrame() or 0;
	if (self.tbTTPNav and self:OnTTPDialog(tbParam)) then
		return;
	end
	local p = self.tbQKFPending;
	if (not p or NowSec() > p.nUntil) then return; end
	if (not string.find(tbParam[1], "đồng đội nào", 1, true)) then
		return;
	end
	self.tbQKFPending = nil;
	local nIdx = nil;
	for i, szOpt in ipairs(tbParam[2] or {}) do
		if (type(szOpt) == "string" and string.find(szOpt, p.szLeader, 1, true)
			and string.find(szOpt, "Online", 1, true)) then
			nIdx = i;
			break;
		end
	end
	if (not nIdx) then
		UiManager:CloseWindow(Ui.UI_SAYPANEL);
		self.nTeleWaitUntil = 0;
		self:Info("Càn khôn phù: không thấy " .. p.szLeader .. " (online) trong danh sách đồng đội.");
		return;
	end
	Ui.tbLogic.tbTimer:Register(1, function()
		Ui(Ui.UI_SAYPANEL):OnListSel("LstSelectArray", nIdx);
		return 0;
	end);
end

function tbXe:HookSayPanel()
	local uiSay = Ui.UI_SAYPANEL and Ui(Ui.UI_SAYPANEL);
	if (not uiSay or type(uiSay.OnOpen) ~= "function") then return; end
	if (uiSay.OnOpen == self.fnSayHook) then return; end
	local fnOld = uiSay.OnOpen;
	self.fnSayHook = function(this, tbParam)
		local r = fnOld(this, tbParam);
		if (tbXe.bOn ~= 0) then pcall(tbXe.OnSayOpen, tbXe, tbParam); end
		return r;
	end
	uiSay.OnOpen = self.fnSayHook;
end

-- Vòng theo sau: bọc pcall để một lỗi Lua không làm bộ hẹn giờ âm thầm dừng hẳn
function tbXe:OnTimer()
	self.nLastTickFrame = GetFrame();
	local bOk, r = pcall(self.OnTimerBody, self);
	if (not bOk) then
		if (self.szLastErr ~= tostring(r)) then
			self.szLastErr = tostring(r);
			self:Info("Lỗi (vẫn chạy tiếp): " .. self.szLastErr);
		end
		return;
	end
	return r;
end

function tbXe:RegisterFollowTimer()
	if (self.nTimerId) then
		pcall(Ui.tbLogic.tbTimer.Close, Ui.tbLogic.tbTimer, self.nTimerId);
	end
	self.nLastTickFrame = GetFrame();
	self.nTimerId = Ui.tbLogic.tbTimer:Register(self.TICK * Env.GAME_FPS, self.OnTimer, self);
end

function tbXe:OnTimerBody()
	if (self.bRunning ~= 1) then
		return 0;
	end
	pcall(tbXe.CheckCfgFile, tbXe);
	-- đã dùng phù mà hộp thoại không tới tay plugin (bị plugin khác chặn / không hiện)
	local tbExp = self.tbDialogExpect;
	if (tbExp and NowSec() > tbExp.nUntil) then
		self.tbDialogExpect = nil;
		if ((self.nLastSayFrame or 0) < tbExp.nFrame) then
			self:Info("Đã dùng " .. tbExp.szWhat .. " nhưng không thấy hộp thoại chọn. Sẽ thử lại / chuyển cách khác.");
			self.tbTTPNav, self.tbQKFPending = nil, nil;
			self.nTeleWaitUntil = 0;
			if (UiManager:WindowVisible(Ui.UI_SAYPANEL) == 1) then
				UiManager:CloseWindow(Ui.UI_SAYPANEL);
			end
		end
	end
	-- vừa dùng phù: đứng yên chờ dịch chuyển xong
	if (self.nTeleWaitUntil and NowSec() < self.nTeleWaitUntil) then
		self:SetStatus("Đang dịch chuyển...");
		return;
	end
	if (UiManager:WindowVisible(Ui.UI_SKILLPROGRESS) == 1) then
		return;
	end

	-- Chết
	if (me.IsDead() == 1) then
		self:FightOff();
		if (self:BattleExits()) then
			-- Tống Kim: sẽ hồi sinh ở hậu doanh (nFightState vẫn là 1) -> nhớ để tự chạy ra
			if (not self.bBtDied) then
				self:Log("TONG KIM da chet -> se hoi sinh o hau doanh, sau do tu chay ra (nFightState=" ..
					tostring(me.nFightState) .. ", hoi_sinh=" .. tostring(self.bRevive) .. ")");
			end
			self.bBtDied, self.tbBtExit, self.tbBtPos = true, nil, nil;   -- (hồi sinh cũng là một lần "nhảy")
		end
		if (self.bRevive == 1) then
			self:SetStatus("Đã chết, hồi sinh rồi chạy lại");
			me.SendClientCmdRevive(0);
			self.nLastGoto = 0;
			return 3 * Env.GAME_FPS;
		end
		self:Stop("Nhân vật đã chết, dừng kéo xe.", 1);
		return 0;
	end
	pcall(self.BtTrackJump, self);

	local szLeader, szWhy = self:GetLeaderName();
	if (not szLeader) then
		self:FightOff();
		self:SetStatus(szWhy, "<color=red>" .. szWhy .. "<color>");
		return;
	end

	local nMyMap = me.GetWorldPos();
	local nLeaderMap = self:GetLeaderMap(szLeader);
	if (not nLeaderMap) then
		self:FightOff();
		self:SetStatus("Không thấy " .. szLeader .. " trong tổ đội",
			"<color=red>" .. szLeader .. " không có trong tổ đội<color>");
		return;
	end

	-- Khác bản đồ: ưu tiên Càn khôn phù, rồi Truyền tống phù vô hạn, cuối cùng tự tìm đường
	if (nLeaderMap ~= nMyMap) then
		self:FightOff();
		local szInfoMap = string.format("Theo: <color=yellow>%s<color> ở %s (khác bản đồ)", szLeader, MapName(nLeaderMap));
		if (self:TryQianKun(szLeader, nLeaderMap)) then
			self:SetStatus("Dùng Càn khôn phù tới " .. szLeader, szInfoMap);
			return;
		end
		if (self:TryUnlimitedTrans(nMyMap, nLeaderMap)) then
			self:SetStatus(self.szTeleWhy or "Dùng Truyền tống phù", szInfoMap);
			return;
		end
		szInfoMap = szInfoMap .. string.format("\n<color=gray>Càn khôn phù: %s. Truyền tống: %s<color>",
			self.szQKFWhy or "-", self.szTeleWhy or "-");
		local nNow = GetTime();
		if (nNow - self.nLastGoto >= 8) then
			self.nLastGoto = nNow;
			local nX, nY = 1500, 3000;   -- điểm tạm khi chưa biết chủ party đứng đâu
			if (self.tbLastPos and self.tbLastPos[1] == nLeaderMap) then
				nX, nY = self.tbLastPos[2], self.tbLastPos[3];
			end
			Map.tbSuperMapLink:StartGoto({ szType = "pos",
				szLink = MapName(nLeaderMap) .. "," .. nLeaderMap .. "," .. math.floor(nX) .. "," .. math.floor(nY) });
		end
		self:SetStatus("Đi bộ sang " .. MapName(nLeaderMap), szInfoMap);
		return;
	end

	-- Cùng bản đồ: đã tới nơi -> đếm lại số lần thử phù cho lần đổi bản đồ sau
	if (self.tbTele and ((self.tbTele.qkf and self.tbTele.qkf.nMap ~= nMyMap)
		or (self.tbTele.ttp and self.tbTele.ttp.nMap == nMyMap))) then
		self.tbTele = nil;
	end
	local pLeader, nLX, nLY = self:FindLeaderOnMap(szLeader);
	if (not nLX) then
		self:FightOff();
		self:SetStatus("Chưa thấy vị trí " .. szLeader);
		return;
	end
	self.tbLastPos = { nMyMap, nLX, nLY };

	-- Cùng bản đồ nhưng rất xa (không thấy trên màn hình): dùng Càn khôn phù nếu có
	if (not pLeader) then
		local _, nMX, nMY = me.GetWorldPos();
		if (math.sqrt((nLX - nMX) ^ 2 + (nLY - nMY) ^ 2) > self.QKF_FAR_SAME_MAP
			and self:TryQianKun(szLeader, nMyMap)) then
			self:SetStatus("Dùng Càn khôn phù tới " .. szLeader);
			return;
		end
	end

	local nDist = nil;
	local nLMpsX, nLMpsY = nil, nil;
	if (pLeader) then
		nLMpsX, nLMpsY = pLeader.GetMpsPos();
		local nMX, nMY = me.GetNpc().GetMpsPos();
		nDist = math.sqrt((nLMpsX - nMX) ^ 2 + (nLMpsY - nMY) ^ 2);
	end

	local bMoving = self:TrackLeader(nLX, nLY);
	local szInfo = string.format("Theo: <color=yellow>%s<color> | %s\nKhoảng cách: %s%s",
		szLeader, MapName(nMyMap), nDist and tostring(math.floor(nDist)) or "xa",
		bMoving and " - chủ party đang đi" or "");

	-- Khoảng "đã sát": chủ party đứng yên và mình ở gần hơn mức này thì thôi chạy
	local nClose = math.floor(self.nFollow * 0.6);
	local bFollow;
	-- Tích "Tự động dùng chiêu buff" (có chiêu): acc chỉ làm người buff / hồi máu (vd. Nga My Từ Hàng Phổ Độ),
	-- không đánh chiêu nào khác, kể cả lúc chiêu buff đang hồi -> chạy như chế độ "Chỉ đi theo + buff"
	local bBuffOnly = (self.bBuff == 1 and #ParseSkills(self.szSkills) > 0);
	if (bBuffOnly and self.nMode == 1) then
		self:LogState("che do: chi buff (o 'Tu dong dung chieu buff' dang tich) -> khong danh chieu khac");
	end
	if (self.nMode == 1 and not bBuffOnly) then
		-- Đánh theo: tới chỗ chủ party thì bật Ctrl+F của game (game tự chọn quái + ra chiêu),
		-- chủ party đi xa / đang đi thì tắt Ctrl+F và bám theo
		local nLeash = self.nFight;
		if (self.bStick == 1) then
			-- chủ party đang đi: bám theo, không đánh; đứng lại: đánh trong bán kính
			bFollow = (not nDist) or nDist > nLeash or (bMoving and nDist > nClose);
		else
			bFollow = (not nDist) or nDist > nLeash;
		end
		if (bFollow and self.nBuffAt) then
			-- đang ra chiêu buff: không tìm đường / bỏ mục tiêu lúc này (sẽ huỷ chiêu), chờ ra xong
			self:ReleaseBuffTarget();
			self:SetStatus("Buff rồi bám theo " .. szLeader, szInfo);
		elseif (bFollow) then
			self:FightOff();
			self:AutoPotion();
			self:GoToLeaderPos(nLX, nLY, nDist);
			-- đang bám theo nhưng vẫn ở gần chủ party: vẫn buff / hồi máu (vd. Nga My Từ Hàng Phổ Độ)
			if (nDist and nDist <= self.nFight) then self:DoBuff(nLMpsX, nLMpsY); end
			self:SetStatus("Bám theo " .. szLeader, szInfo);
		elseif (self:DismountForFight(nLMpsX, nLMpsY)) then
			-- vừa xuống ngựa (tích "Đánh dưới ngựa"), đánh ở tick sau
			self:SetStatus("Xuống ngựa để đánh", szInfo);
		else
			self:FightOn();
			self:HideFightHead();
			self:DoBuff(nLMpsX, nLMpsY);
			self:SetStatus("Đánh quanh " .. szLeader .. " (Ctrl+F)", szInfo);
		end
	else
		-- Chỉ đi theo + buff
		self:FightOff();
		if (self.bStick == 1) then
			bFollow = (not nDist) or nDist > self.nFollow or (bMoving and nDist > nClose);
		else
			bFollow = (not nDist) or nDist > self.nFollow;
		end
		if (bFollow and (self.nBuffAt or self.nBuffWait)) then
			-- đang ra chiêu buff: chờ ra xong rồi mới chạy (tìm đường lúc này sẽ huỷ chiêu)
			self:DoBuff(nLMpsX, nLMpsY);
			self:SetStatus("Buff rồi bám theo " .. szLeader, szInfo);
		elseif (bFollow) then
			self:GoToLeaderPos(nLX, nLY, nDist);
			-- vẫn ở gần chủ party (trong bán kính đánh): vừa chạy theo vừa buff
			if (nDist and nDist <= self.nFight) then self:DoBuff(nLMpsX, nLMpsY); end
			self:SetStatus("Bám theo " .. szLeader, szInfo);
		else
			self:DoBuff(nLMpsX, nLMpsY);
			self:SetStatus("Đứng cạnh, buff cho " .. szLeader, szInfo);
		end
	end
end

----------------------------------------------------------------------
-- Tự theo sau khi có tổ đội (không cần bấm Bắt đầu)
-- Kiểm tra mỗi giây:
--   * đang trong đội, không phải chủ party, ô "Tự theo sau" bật -> tự Bắt đầu
--   * rời đội / thành chủ party mà đang theo do tự bật -> tự Dừng
--   * bấm Dừng bằng tay khi đang trong đội -> không tự bật lại cho tới khi rời đội
----------------------------------------------------------------------
tbXe.WATCH_GAP = 1;   -- giây

function tbXe:AutoWatch()
	self.nLastWatchFrame = GetFrame();
	if (not me or not me.szName or me.szName == "") then
		return;
	end
	-- plugin khác (vd. auto đánh mở Tu luyện châu) có thể gỡ hook: gắn lại nếu mất
	pcall(self.HookSayPanel, self);
	pcall(self.HookInvite, self);
	pcall(self.HookInitAttack, self);
	pcall(self.HookTargetIndex, self);
	pcall(self.CheckFollowTimer, self);
	pcall(self.FlushLog, self);
	self:EnsureLoaded();
	if (self.bOn == 0) then
		if (self.bRunning == 1) then
			self.bAutoStarted = false;
			self:Stop("Kéo xe đang TẮT, dừng theo sau.");
		end
		return;
	end
	local _, tbList = me.GetTeamInfo();
	local bInTeam = (tbList ~= nil and #tbList > 0);

	if (not bInTeam) then
		self.bSuppressAuto = false;
		if (self.bRunning == 1 and self.bAutoStarted) then
			self.bAutoStarted = false;
			self:Stop("Đã rời tổ đội, dừng theo sau.");
		end
		return;
	end

	local szLeader = self:GetLeaderName();
	if (not szLeader) then
		-- trong đội nhưng mình là chủ party (hoặc không xác định được người cần theo)
		if (self.bRunning == 1 and self.bAutoStarted) then
			self.bAutoStarted = false;
			self:Stop("Bạn đang là chủ party, dừng theo sau.");
		end
		return;
	end

	if (self.bRunning ~= 1 and self.bAutoStart == 1 and not self.bSuppressAuto) then
		self:Start();
		self.bAutoStarted = true;
	end
end

-- Sự kiện đồng bộ vị trí của game (có cả sau khi dịch chuyển / đổi bản đồ), không phụ thuộc bộ hẹn giờ:
-- nếu bộ theo dõi nền hoặc vòng theo sau đã dừng thì chạy lại.
function tbXe:OnSyncPosition()
	local nNow = GetFrame();
	if (nNow - (self.nLastSyncCheck or 0) < Env.GAME_FPS) then return; end   -- tối đa 1 lần/giây
	self.nLastSyncCheck = nNow;
	if (nNow - (self.nLastWatchFrame or 0) > 3 * Env.GAME_FPS) then
		self.nWatchTimerId = nil;
		pcall(self.StartWatch, self);
	elseif (nNow - (self.nLastSelfFrame or 0) > 3 * Env.GAME_FPS) then
		self.nSelfTimerId = nil;
		pcall(self.StartSelfTimer, self);
	end
	pcall(self.CheckFollowTimer, self);
end

-- Đang chạy mà vòng theo sau không còn chạy (bộ hẹn giờ bị huỷ khi đổi bản đồ / tải lại thế giới) -> đăng ký lại
tbXe.TIMER_STALL = 6;   -- giây
function tbXe:CheckFollowTimer()
	if (self.bRunning ~= 1) then return; end
	if (GetFrame() - (self.nLastTickFrame or 0) > self.TIMER_STALL * Env.GAME_FPS) then
		self:RegisterFollowTimer();
		self:Info("Vòng theo sau bị dừng (có thể do đổi bản đồ), đã chạy lại.");
	end
end

function tbXe:StartWatch()
	if (self.nWatchTimerId) then
		pcall(Ui.tbLogic.tbTimer.Close, Ui.tbLogic.tbTimer, self.nWatchTimerId);
		self.nWatchTimerId = nil;
	end
	if (not Ui.tbLogic or not Ui.tbLogic.tbTimer) then
		return;
	end
	self.nWatchTimerId = Ui.tbLogic.tbTimer:Register(self.WATCH_GAP * Env.GAME_FPS, function()
		pcall(tbXe.AutoWatch, tbXe);
	end);
	pcall(self.StartSelfTimer, self);
end

----------------------------------------------------------------------
function tbXe:Reload()
	local szFile = "\\interface\\KTKeoXe\\KTKeoXe.lua";
	assert(loadstring(KFile.ReadTxtFile(szFile), szFile))();
	self:Info("Đã tải lại script.");
end

Ui:RegisterNewUiWindow("UI_KTKEOXE", "KTKeoXe", {"a", 380, 10}, {"b", 600, 90}, {"c", 700, 90});

-- Phím tắt Alt+J: Bật / Tắt Kéo xe (công tắc chung, như ô "Bật Kéo xe" trong Alt+K)
local tCmdSelf = { 'Ui:GetClass("KTKeoXe"):ToggleOn()', "KTKeoXeSelf", "", "Alt+J" };   -- (giữ tên lệnh cũ; Alt+Q trùng phím thoát game)
AddCommand(tCmdSelf[4], tCmdSelf[3], tCmdSelf[2], UiShortcutAlias.emKSTATE_INGAME);
UiShortcutAlias:AddAlias(tCmdSelf[2], tCmdSelf[1]);

-- Phím tắt Alt+D: bật / tắt "Đánh theo khoảng cách" (Alt+H đã là phím của plugin San Hải Tặc)
local tCmdDist = { 'Ui:GetClass("KTKeoXe"):ToggleSelfFight()', "KTKeoXeDist", "", "Alt+D" };
AddCommand(tCmdDist[4], tCmdDist[3], tCmdDist[2], UiShortcutAlias.emKSTATE_INGAME);
UiShortcutAlias:AddAlias(tCmdDist[2], tCmdDist[1]);

-- Gắn tự nhận lời mời ngay khi nạp, và gắn lại khi vào game
-- (phòng plugin khác nạp sau ghi đè hàm nhận lời mời)
pcall(tbXe.HookInvite, tbXe);
pcall(tbXe.HookSayPanel, tbXe);
pcall(tbXe.StartWatch, tbXe);
if (not tbXe.bSyncRegistered and UiNotify and UiNotify.RegistNotify and UiNotify.emCOREEVENT_SYNC_POSITION) then
	tbXe.bSyncRegistered = true;
	function tbXe:OnSyncPositionSafe()
		pcall(tbXe.OnSyncPosition, tbXe);
	end
	UiNotify:RegistNotify(UiNotify.emCOREEVENT_SYNC_POSITION, tbXe.OnSyncPositionSafe, tbXe);
end
tbXe.EnterGame_bak = tbXe.EnterGame_bak or Ui.EnterGame;
function Ui:EnterGame()
	tbXe.EnterGame_bak(Ui);
	pcall(tbXe.HookInvite, tbXe);
	pcall(tbXe.HookSayPanel, tbXe);
	-- nhân vật mới vào: nạp lại cấu hình riêng, bật bộ theo dõi tự theo sau
	tbXe.szLoadedFor = nil;
	tbXe.nNoTrainFlyUntil = nil;
	tbXe.tbTele = nil;
	tbXe.tbDialogExpect = nil;
	tbXe.tbTTPNav = nil;
	tbXe.bSuppressAuto = false;
	tbXe.bAutoStarted = false;
	pcall(tbXe.StartWatch, tbXe);
end

local tCmd = { "UiManager:SwitchWindow(Ui.UI_KTKEOXE)", "KTKeoXe", "", "Alt+K", "Alt+K", "Kéo xe" };
AddCommand(tCmd[4], tCmd[3], tCmd[2], tCmd[7] or UiShortcutAlias.emKSTATE_INGAME);
UiShortcutAlias:AddAlias(tCmd[2], tCmd[1]);
