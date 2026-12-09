hg.db = hg.db or {}

function hg.db.Connect()
    local standart_tbl = {
        dbmodule = "sqlite",
        hostname = "your_MySQLServerAddres",
        username = "your_username",
        password = "your_password",
        database = "your_db",
        port = 3306
    }

    if not file.Exists("zcity", "DATA") then
        file.CreateDir("zcity")
    end

    if not file.Exists("zcity/sql.json", "DATA") then
        file.Write("zcity/sql.json", util.TableToJSON(standart_tbl, true))
    end

    local cfg = file.Exists("zcity/sql.json", "DATA") and
        util.JSONToTable(file.Read("zcity/sql.json", "DATA")) or
        standart_tbl

    mysql:SetModule(cfg.dbmodule)
    mysql:Connect(cfg.hostname, cfg.username, cfg.password, cfg.database, cfg.port)
end

hook.Add("InitPostEntity", "zbDatabaseConnect", function()
	hg.db.Connect()
end)

hook.Add("DatabaseConnected", "DB_Think", function()
	timer.Create("zbDatabaseThink", 0.5, 0, function()
		mysql:Think()
	end)
end)