local PLAYER = FindMetaTable("Player")
if not HookGetRagdollEntity then HookGetRagdollEntity = PLAYER.GetRagdollEntity end
function PLAYER:GetRagdollEntity()
	local ent = self:GetNWEntity("RagdollDeath")
	return IsValid(ent) and ent or HookGetRagdollEntity(self)
end

function PLAYER:CreateRagdoll()
	return false
end

local hook_Run = hook.Run
hook.Add("OnEntityCreated", "bull_add", function(npc)
	timer.Simple(0, function()
		if IsValid(npc) then
			if npc:IsNPC() or string.Explode( "_" , npc:GetClass() ) == "terminator" then
				for i, ent in pairs(ents.FindByClass("npc_bullseye")) do
					if IsValid(ent) and IsValid(ent.ply) then npc:AddEntityRelationship(ent, npc:Disposition(ent.ply)) end
				end
			end
		end
	end)
end)
local vecZero = Vector(0,0,0)

--[[

ValveBiped.Bip01_Pelvis 12.775918006897
ValveBiped.Bip01_Spine2 24.36336517334
ValveBiped.Bip01_R_UpperArm     3.4941370487213
ValveBiped.Bip01_L_UpperArm     3.441034078598
ValveBiped.Bip01_L_Forearm      1.7655730247498
ValveBiped.Bip01_L_Hand 1.0779889822006
ValveBiped.Bip01_R_Forearm      1.7567429542542
ValveBiped.Bip01_R_Hand 1.0214320421219
ValveBiped.Bip01_R_Thigh        10.212161064148
ValveBiped.Bip01_R_Calf 4.9580898284912
ValveBiped.Bip01_Head1  5.169750213623
ValveBiped.Bip01_L_Thigh        10.213202476501
ValveBiped.Bip01_L_Calf 4.9809679985046
ValveBiped.Bip01_L_Foot 2.3848159313202
ValveBiped.Bip01_R_Foot 2.3848159313202

12.775918006897 0
24.36336517334  3
3.4941370487213 9
3.441034078598  14
1.7655730247498 15
1.0779889822006 16
1.7567429542542 10
1.0214320421219 11
10.212161064148 18
4.9580898284912 19
5.169750213623  6
10.213202476501 22
4.9809679985046 23
2.3848159313202 24
2.3848159313202 20
]]--

hg = hg or {}

hg.cachedmodels = {}

local function cacheModel(ragdoll)
	local model = ragdoll:GetModel()
		
	if not hg.cachedmodels[model] then
		local tbl = {}
		hg.cachedmodels[model] = {}
		for i = 0,ragdoll:GetPhysicsObjectCount()-1 do
			tbl[i] = ragdoll:GetBoneName(ragdoll:TranslatePhysBoneToBone(i))
		end

		for i, bone in pairs(tbl) do
			hg.cachedmodels[model][bone] = i
		end
	end
end

hg.cacheModel = cacheModel

local IdealMassPlayer = hg.IdealMassPlayer

local fixbones = {
	["ValveBiped.Bip01_Pelvis"] = true,
	["ValveBiped.Bip01_L_Thigh"] = true,
	["ValveBiped.Bip01_R_Thigh"] = true,
	["ValveBiped.Bip01_R_Calf"] = true,
	["ValveBiped.Bip01_L_Calf"] = true,
	//["ValveBiped.Bip01_L_Hand"] = true,
}

local function needsSeatPoseCorrection(seat)
	return (seat.GlideSeatIndex or seat.fphysSeat) and seat:GetModel() == "models/nova/airboat_seat.mdl"
end

local function getSeatPoseFrame(ply, seat)
	local origin = seat:GetPos()
	if seat.GlideSeatIndex then
		local leftBone = ply:LookupBone("ValveBiped.Bip01_L_Thigh")
		local rightBone = ply:LookupBone("ValveBiped.Bip01_R_Thigh")
		local leftHip = leftBone and ply:GetBoneMatrix(leftBone)
		local rightHip = rightBone and ply:GetBoneMatrix(rightBone)
		if leftHip and rightHip then
			local left, right = leftHip:GetTranslation(), rightHip:GetTranslation()
			local riderRight = (right - left):GetNormalized()
			local up = seat:GetUp()
			if riderRight:Cross(up):LengthSqr() > 0.0001 then
				local hipCenter = (left + right) * 0.5
				local lateralOffset = (hipCenter - origin):Dot(riderRight)
				return origin + riderRight * lateralOffset, riderRight:AngleEx(up)
			end
		end
	end
	return origin, seat:LocalToWorldAngles(Angle(0, 90, 0))
end

function hg.Ragdoll_Create(ply)
	local Data = duplicator.CopyEntTable( ply )
	local ragdoll = ents.Create("prop_ragdoll")
	duplicator.DoGeneric( ragdoll, Data )

	ragdoll:SetPos(ply:GetPos())
	ragdoll:SetAngles(ply:GetAngles())
	--ragdoll:SetVelocity(ply:GetVelocity())
	ragdoll:SetModel(ply:GetModel())
	ragdoll.CurAppearance = table.Copy(ply.CurAppearance)

	local bodygroups = ply:GetBodyGroups()
	ragdoll:SetCollisionGroup(COLLISION_GROUP_WEAPON)
	ragdoll:Spawn()
	ragdoll:Activate()
	ragdoll:AddEFlags(EFL_NO_DAMAGE_FORCES + EFL_DONTBLOCKLOS)
	--ragdoll:AddFlags(FL_NOTARGET)
	--ply:AddFlags(FL_NOTARGET)

	hg.queue_ragdolls[ragdoll] = {}

	if IsValid(ply.bull) then ply.bull:Remove() ply.bull = nil end
	ragdoll.bull = ents.Create("npc_bullseye")
	local bull = ragdoll.bull
	bull.ply = ply
	bull.rag = ragdoll
	local eyeatt = ragdoll:GetAttachment(ragdoll:LookupAttachment("eyes"))
	local bodyphy = ragdoll:GetPhysicsObjectNum(10)
	if !bodyphy then return end
	bull:SetPos(bodyphy:GetPos()+bodyphy:GetAngles():Right()*7)
	--bull:SetPos( eyeatt.Pos + eyeatt.Ang:Up() * 3.5 )
	bull:SetAngles( ragdoll:GetAngles() )
	bull:SetMoveType(MOVETYPE_OBSERVER)
	--bull:SetCollisionGroup(COLLISION_GROUP_BREAKABLE_GLASS)
	bull:SetKeyValue( "targetname", "Bullseye" )
	--bull:SetParent(ragdoll, ragdoll:LookupAttachment("eyes"))
	bull:SetKeyValue( "health","9999" )
	bull:SetKeyValue( "spawnflags","256" )
	bull:Spawn()
	bull:Activate()
	bull:SetNotSolid(true)
	
	--bull:SetCollisionBoundsWS(-Vector(5,5,5),Vector(5,5,5))
	--bull:SetSurroundingBounds(-Vector(50,50,50),Vector(50,50,50))
	--[[local enta = ents.Create("prop_dynamic")
	enta:SetPos(bull:GetPos())
	enta:SetAngles(bull:GetAngles())
	enta:SetModel("models/props_junk/metal_paintcan001a.mdl")
	enta:SetParent(bull)
	enta:Spawn()
	enta:SetNotSolid(true)
	bull:CallOnRemove("asdsad",function() enta:Remove() end)--]]
	
	for i, ent in ipairs(ents.FindByClass("npc_*")) do
		if not IsValid(ent) or not ent.AddEntityRelationship then continue end
		ent:AddEntityRelationship(bull, ent:Disposition(ply))
	end


	for i, ent in ipairs(ents.FindByClass("terminator_*")) do
		if not IsValid(ent) or not ent.AddEntityRelationship then continue end
		ent:AddEntityRelationship(bull, ent:Disposition(ply))
	end

	ragdoll:CallOnRemove("removeBull", function()
		hg.queue_ragdolls[ragdoll] = nil

		if IsValid(ragdoll.bull) then
			ragdoll.bull:Remove()
		end
	end)
	ragdoll:AddCallback("PhysicsCollide", function(outEnt, data) hook_Run("Ragdoll Collide", ragdoll, data) end)
	local velocity = ply:GetVelocity()
	--local phys = ragdoll:GetPhysicsObject()
	--if IsValid(phys) then --phys:SetMass(20)
	--end
	
	--[[local phys = ragdoll:GetPhysicsObject()
	if IsValid(phys) then
		phys:SetMass(20)
	end]]--

	local model = ragdoll:GetModel()
	
	cacheModel(ragdoll)

	local veh = ply:GetVehicle()
	local poseOrigin, poseAngles
	local weldTarget, weldOffset, onFootOffset
	if IsValid(veh) then
		veh.rags = veh.rags or {}
		table.insert(veh.rags, ragdoll)
		local parent = veh:GetParent()
		weldTarget = IsValid(parent) and parent or veh
		ragdoll:SetParent(weldTarget)

		if needsSeatPoseCorrection(veh) then
			poseOrigin, poseAngles = getSeatPoseFrame(ply, veh)
		else
			ply:SetEyeAngles(angle_zero)
			weldOffset = veh:GetUp() * 5
			if veh:GetClass() == "prop_vehicle_airboat" and veh:GetInternalVariable("EnableGun") then
				weldOffset:Add(veh:GetRight() * 10)
			end
		end
	else
		onFootOffset = ply:GetPos() - ply:GetBoneMatrix(0):GetTranslation() + vector_up * 36
	end

	for physNum = 0, ragdoll:GetPhysicsObjectCount() - 1 do
		local phys = ragdoll:GetPhysicsObjectNum(physNum)
		local bone = ragdoll:TranslatePhysBoneToBone(physNum)
		if bone < 0 then continue end
		local matrix = ply:GetBoneMatrix(bone)
		local bonePos, boneAng = matrix:GetTranslation(), matrix:GetAngles()
		if poseAngles then
			bonePos, boneAng = WorldToLocal(bonePos, boneAng, poseOrigin, poseAngles)
			bonePos, boneAng = veh:LocalToWorld(bonePos), veh:LocalToWorldAngles(boneAng)
		elseif onFootOffset then
			bonePos = bonePos + onFootOffset
		end
		ply.AddForceRag = ply.AddForceRag or {}
		ply.AddForceRag[physNum] = ply.AddForceRag[physNum] or {}
		local vel = (ply.AddForceRag[physNum][2] or vecZero) * math.max(0, (ply.AddForceRag[physNum][1] or CurTime()) - CurTime()) / 0.25
		
		--print(ragdoll:GetBoneName(ragdoll:TranslatePhysBoneToBone(hg.cachedmodels[model][ragdoll:GetBoneName(bone)])),ragdoll:GetBoneName(bone),IdealMassPlayer[ragdoll:GetBoneName(bone)])
		
		phys:SetMass(IdealMassPlayer[ragdoll:GetBoneName(bone)] or 4)
		phys:SetVelocity(velocity)
		phys:ApplyForceCenter(vel)

		--phys:SetContents(bit.band(phys:GetContents(), bit.bnot(MASK_SHOT)))
		
		ply.AddForceRag[physNum][2] = vecZero
		
		/*local ent = Entity(1)
		for i=0, ent:GetNumPoseParameters() - 1 do
			local min, max = ent:GetPoseParameterRange( i )
			print( ent:GetPoseParameterName( i ) .. ' ' .. min .. " / " .. max )
		end*/

		local bonename = ragdoll:GetBoneName(bone)
		local hitgroup = hg.bonetohitgroup[bonename]--( ent:IsPlayer() and tr.HitGroup or hg.bonetohitgroup[bonename])
		
		if hg.amputeetable[bonename] and ply.organism[hg.amputeetable[bonename].."amputated"] then
			--phys:SetContents(CONTENTS_EMPTY)
			Gib_RemoveBone(ragdoll, bone, physNum, true)
			--phys:SetCollisionGroup(COLLISION_GROUP_WORLD)
		end

		phys:SetPos(weldOffset and bonePos + weldOffset or bonePos)
		phys:SetAngles(boneAng)

		if IsValid(weldTarget) then
			if fixbones[bonename] then
				local weld = constraint.Weld(ragdoll, weldTarget, physNum, 0, 10000, false, false)

				ragdoll.welds = ragdoll.welds or {}
				table.insert(ragdoll.welds, weld)
				if IsValid(weld) then
					weld:CallOnRemove("removeOwO", function()
						if ragdoll.removingwelds then return end
						//hook.Run("CanExitVehicle", ply, veh)
						if !hg.leaveveh then hg.fallfromveh = true end
						hg.leaveveh = true
						if IsValid(ply) then ply:ExitVehicle() end

						table.RemoveByValue(veh.rags, ragdoll)

						timer.Simple(0.1, function()
							if IsValid(ragdoll) then
								for physNum = 0, ragdoll:GetPhysicsObjectCount() - 1 do
									local phys = ragdoll:GetPhysicsObjectNum(physNum)
									local bone = ragdoll:TranslatePhysBoneToBone(physNum)
									phys:SetMass(IdealMassPlayer[ragdoll:GetBoneName(bone)] or 4)
								end
							end
						end)

						if ragdoll.welds then
							for i, weld in pairs(ragdoll.welds) do
								if IsValid(weld) then weld:Remove() end
							end
							
							ragdoll.welds = nil
						end

						if IsValid(ply.nocollide1) then
							ply.nocollide1:Remove()
							ply.nocollide1 = nil
						end

						if IsValid(ply.nocollide2) then
							ply.nocollide2:Remove()
							ply.nocollide2 = nil
						end
					end)
				end
			end
		end

		if weldOffset then phys:SetPos(bonePos) end
		if bonename == "ValveBiped.Bip01_Head1" and not (poseAngles and veh.GlideSeatIndex) then
			local _,ang = LocalToWorld(vecZero,Angle(-80,0,90),vecZero,ply:EyeAngles())
			phys:SetAngles(ang)
		end
		--phys:EnableDrag(true)
		--phys:SetDragCoefficient( 1500 )
		--phys:SetDamping(0,2)
		--print(bone)
		--[[if !string.find(ragdoll:GetBoneName(bone),"L") then
			phys:EnableMotion(false)
		end--]]
		phys:Wake()
	end

	ragdoll:SetNWString("PlayerName", ply:GetNWString("PlayerName") or ply:Name())
	ragdoll:SetNWVector("PlayerColor", ply:GetPlayerColor())
	--print(ply:GetNetVar("Accessories","none"))
	--timer.Simple(1,function()
	--print(ragdoll:GetNetVar("Accessories","none"))
	--end)

	ply:SetNWEntity("FakeRagdoll",ragdoll)

	ragdoll:SetNWEntity("ply", ply)
	--ply:SetPos(ragdoll:GetPos())

	--[[if ply.organism.LodgedEntities then
		timer.Simple(0, function()
			for lodged, settings in pairs(ragdoll.organism.LodgedEntities) do
				constraint.RemoveConstraints(lodged, "Weld")

				timer.Simple(0, function()
					local phys_obj = ragdoll:GetPhysicsObjectNum(settings.PhysBoneID)
					local pos, ang = LocalToWorld(settings.OffsetPos, settings.OffsetAng, phys_obj:GetPos(), phys_obj:GetAngles())

					lodged:SetPos(pos)
					lodged:SetAngles(ang)
					
					constraint.Weld(lodged, ragdoll, 0, settings.PhysBoneID, 0, true, false)			
					
					lodged:SetPos(pos)
					lodged:SetAngles(ang)
				end)
			end
		end)
	end]]

	hook_Run("Ragdoll_Create", ply, ragdoll)
	
	ragdoll.ply = ply
	ApplyAppearanceRagdoll(ragdoll, ply)
	return ragdoll
end

local Ragdoll_Create = hg.Ragdoll_Create
util.AddNetworkString("Player Ragdoll")
local function NET_Fake(self, ply, send)
	ply:SetNWEntity("FakeRagdoll",self)
	net.Start("Player Ragdoll")
	net.WriteEntity(ply)
	net.WriteEntity(self)
	--net.WriteInt(self:EntIndex(),32)
	if IsValid(send) and send:IsPlayer() then
		net.Send(send)
	else
		net.Broadcast()
	end
end

local function NET_Fake2(num, ply, send)
	ply:SetNWEntity("FakeRagdoll", Entity(num))
	net.Start("Player Ragdoll")
	net.WriteEntity(ply)
	net.WriteEntity(Entity(num) or NULL)
	--net.WriteInt(num,32)
	if IsValid(send) and send:IsPlayer() then
		net.Send(send)
	else
		net.Broadcast()
	end
end

local function NET_Up(ply, send)
	net.Start("Player Ragdoll")
	net.WriteEntity(ply)
	net.WriteEntity(NULL)
	--net.WriteInt(0,32)
	if IsValid(send) and send:IsPlayer() then
		net.Send(send)
	else
		net.Broadcast()
	end
end

hook.Add("PlayerSpawn", "Fake", function(ply)
	ply:RemoveFlags(FL_NOTARGET)
	ply:SetCollisionGroup(COLLISION_GROUP_PLAYER)
	if OverrideSpawn then return end
	ply.getUpCrouch = nil
	if ply.gottarespawn then
		ply:SetNWEntity("RagdollDeath", NULL)
		ply.gottarespawn = nil
	end
	--NET_Fake2(0, ply)
	timer.Simple(.1, function()
		if IsValid(ply.organism) then
			ply.organism.holdingbreath = false
		end
	end)
	ply:SetCanZoom(false)
end)

-- local FrameTimeS
-- local LastTick = 0


-- hook.Add("Tick", "FPS Check", function()
-- 	FrameTimeS = SysTime() - (LastTick or SysTime())
-- 	LastTick = SysTime()

-- 	local tps = 1 / FrameTimeS

-- 	if tps < 66 then
-- 		print(tps)
-- 	end
-- end)

hg.ragdollFake = hg.ragdollFake or {}
--local ragdollFake = hg.ragdollFake
hook.Add("DoPlayerDeath", "Fake", function(ply)
	local ragdoll = ply.FakeRagdoll
	--if not IsValid(ragdoll) then return end
	if (not ply.Removed) and not IsValid(ragdoll) then
		ragdoll = Ragdoll_Create(ply)
		ply.FakeRagdoll = ragdoll
		NET_Fake(ragdoll, ply)
	end

	if not IsValid(ragdoll) then return end
	if IsValid(ragdoll.bull) then ragdoll.bull:Remove() end
	
	ply:SetNWEntity("RagdollDeath", ragdoll)
	ragdoll:SetNetVar("wounds", ply:GetNetVar("wounds"))
	ragdoll:SetNetVar("arterialwounds", ply:GetNetVar("arterialwounds"))
	ply.RagdollDeath = ragdoll
end)

hook.Add("PostPlayerDeath", "Garbage", function(ply)
	local ragdoll = HookGetRagdollEntity(ply)
	if IsValid(ragdoll) then ragdoll:Remove() end

	ply:SetNWEntity("FakeRagdoll", NULL)
	--ply:SetNWEntity("RagdollDeath", ragdoll)

	ply.FakeRagdoll = nil
	hg.ragdollFake[ply] = nil
	
	ply.fakecd = 0
	ply.viewmode = 3
end)

local function RemoveRag(self, ply)
	if self.override then return end
	if not IsValid(ply) or ply.FakeRagdoll ~= self then return end
	ply.FakeRagdoll = nil
	ply.Removed = true
	if ply:Alive() then ply:Kill() end
	NET_Fake2(-1, ply)
	ply.Removed = false
end

hg.queue_ragdolls = hg.queue_ragdolls or {}
hg.humans_cached = hg.humans_cached or {}

hook.Add("SetupPlayerVisibility", "fuckragdolls", function( ply )
	local queue = hg.queue_ragdolls

	for ent, tbl in pairs(queue) do--ему, наверное, больно
		if not IsValid(ent) then queue[ent] = nil continue end
		if queue[ent].count == #hg.humans_cached then queue[ent] = nil continue end
		if queue[ent][ply] then continue end

		if IsValid(ent) then
			AddOriginToPVS( ent:GetPos() )
			queue[ent][ply] = true
			queue[ent].count = (queue[ent].count or 0) + 1
		end
	end

end)

hook.Add("SetupPlayerVisibility", "ragdollview", function( ply )
	local ent = IsValid(hg.ragdollFake[ply]) and hg.ragdollFake[ply] or ply:GetNWEntity("FakeRagdoll")
	
	if IsValid(ent) and !ent:TestPVS(ply) then
		AddOriginToPVS(ent:GetPos())
	end
end)

function hg.SavePoses(ply)
	ply.poses = {}
	if IsValid(ply.FakeRagdoll) then
		for i = 0, ply.FakeRagdoll:GetPhysicsObjectCount() - 1 do
			local obj = ply.FakeRagdoll:GetPhysicsObjectNum(i)
			local p, a = obj:GetPos(), obj:GetAngles()
			ply.poses[ply.FakeRagdoll:GetBoneName(ply.FakeRagdoll:TranslatePhysBoneToBone(i))] = {p, a}
		end
	end
end

function hg.ApplyPoses(ply)
	if IsValid(ply.FakeRagdoll) and ply.poses then
		for i, t in pairs(ply.poses) do
			local bon = ply.FakeRagdoll:TranslateBoneToPhysBone(ply.FakeRagdoll:LookupBone(i))

			local obj = ply.FakeRagdoll:GetPhysicsObjectNum(bon)

			obj:SetPos(t[1])
			obj:SetAngles(t[2])
			obj:EnableMotion(false)

			timer.Simple(0.1, function()
				if IsValid(obj) then
					obj:EnableMotion(true)
				end
			end)
		end
	end
end

local getUpMins = Vector(-10, -10, 0)
local getUpStandMaxs = Vector(10, 10, 72)
local getUpDuckMaxs = Vector(10, 10, 36)
local getUpDuckCenter = (getUpMins + getUpDuckMaxs) * 0.5

local function getUpTrace(ply)
	return {
		filter = {ply, ply.FakeRagdoll},
		mask = MASK_PLAYERSOLID,
		collisiongroup = COLLISION_GROUP_PLAYER_MOVEMENT
	}
end

local function isGetUpTraceClear(result)
	return not result.Hit and not result.StartSolid and not result.AllSolid
end

local function fitsGetUpHull(trace, feet, maxs)
	trace.start, trace.endpos = feet, feet
	trace.mins, trace.maxs = getUpMins, maxs
	return isGetUpTraceClear(util.TraceHull(trace))
end

local function canEnterRagdoll(ply)
	local feet = ply:GetPos()
	return util.IsInWorld(feet + getUpDuckCenter) and fitsGetUpHull(getUpTrace(ply), feet, getUpDuckMaxs)
end

function hg.Fake(ply, huyragdoll, no_freemove, force)
	if not IsValid(ply) then return end
	ply.switchingseat = nil
	if ply:GetMoveType() == 0 then return end
	local inVehicle = ply.InVehicle and ply:InVehicle()
	if inVehicle and not force then return end
	local ragdoll = huyragdoll
	if IsValid(ragdoll) then
		ply:SetNWEntity("FakeRagdoll", ragdoll)
		ragdoll:SetNWEntity("ply", ply)
		hook_Run("Ragdoll_Create", ply, ragdoll)
	else
		if IsValid(ply.FakeRagdoll) or not (ply:IsPlayer() and ply:Alive()) then return end
		if not inVehicle and not canEnterRagdoll(ply) then return end
		ragdoll = Ragdoll_Create(ply, true)
	end
	if !IsValid(ragdoll) then return end
	ragdoll:CallOnRemove("Fake", RemoveRag, ply)
	ply.fakecd = CurTime() + 1// + ply.organism.shock / 10
	NET_Fake(ragdoll, ply)
	
	ply.FakeRagdoll = ragdoll
	ply.getUpCrouch = nil

	if IsValid(ply.FakeRagdollOld) then
		ply.FakeRagdollOld:Remove()
	end

	ply.FakeRagdollOld = nil
	ply.OldRagdoll = nil

	if timer.Exists("faking_up"..ply:EntIndex()) then
		timer.Remove("faking_up"..ply:EntIndex(), 0)
	end

	//if ragdoll:GetVelocity():LengthSqr() < (200 * 200) or ply:InVehicle() then hg.SetFreemove(ply,not no_freemove) end

	hg.ragdollFake[ply] = ragdoll
	ply.ActiveWeapon = ply:GetActiveWeapon()
	hook_Run("Fake", ply, ragdoll, listArmor)
	
	--timer.Simple(0,function()
		ply:DrawWorldModel(false)
		ply:DrawShadow(false)
		local pos = ply:GetPos()
		//ply:Spectate(OBS_MODE_FREEZECAM)
		//ply:UnSpectate()
		--ply:SetSolidFlags(bit.bor(ply:GetSolidFlags(), FSOLID_NOT_SOLID, FSOLID_TRIGGER, FSOLID_USE_TRIGGER_BOUNDS))
		ply:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
		ply:SetPos(pos)
		ply:SetNoDraw(false)
		ply:SetRenderMode(RENDERMODE_NONE)
		//ply:ExitVehicle()
	--end)

	timer.Simple(0, function() -- bandaid shitfix for now
		ply:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
	end)

	if ply:FlashlightIsOn() then ply:Flashlight(false) end
	ply.oldCanUseFlashlight = ply:CanUseFlashlight()
	ply:AllowFlashlight(false)
	if ply:IsOnFire() then
		timer.Simple(0.1,function()
			--ragdoll:Ignite(30 * ((ragdoll.shouldburn or 0) + 1),16)
			ply:Extinguish()
			--ragdoll.fires = ply.fires
			if ply.fires then
				for fire, pos in pairs(ply.fires) do
					fire:Remove()
					local fire = CreateVFire(ragdoll, ragdoll:GetPos(), vector_up, 50, ragdoll)
				end
			end
		end)
	end
	ply:DropObject()
end

local hg_ragdollcombat = ConVarExists("hg_ragdollcombat") and GetConVar("hg_ragdollcombat") or CreateConVar("hg_ragdollcombat", 0, {FCVAR_ARCHIVE, FCVAR_NOTIFY, FCVAR_REPLICATED}, "Toggle ragdoll combat-like ragdoll mode (walking, running in ragdoll, etc.)", 0, 1)

local veczero = Vector(0,0,0)
function hg.SetFreemove(ply, set)
	if ply:InVehicle() or IsValid(ply.OldRagdoll) then return end
	if set then
		ply.lastFakeTime = hg_ragdollcombat:GetBool() and 9999 or 1
		ply.lastFake = CurTime() + ply.lastFakeTime
		//ply:SetNetVar("lastFake", ply.lastFake)
		ply:SetMoveType(MOVETYPE_WALK)
		local hull = Vector(5,5,5)
		ply:SetHull(-Vector(hull,hull,0),Vector(hull,hull,72))
		ply:SetHullDuck(-Vector(hull,hull,0),Vector(hull,hull,36))
		ply:SetViewOffset(Vector(0,0,64))
		ply:SetViewOffsetDucked(Vector(0,0,34))
	else
		ply.lastFake = 0
		ply.lastFakeTime = 0
		//ply:SetNetVar("lastFake",0)
		//if ply:GetMoveType() != (ply:InVehicle() and MOVETYPE_NOCLIP or MOVETYPE_NONE) then
			//ply:SetMoveType(ply:InVehicle() and MOVETYPE_NOCLIP or MOVETYPE_NONE)
		//end
		ply:SetMoveType(MOVETYPE_NOCLIP)
		local hull = Vector(1, 1, 1)
		local hull2 = Vector(1, 1, 0)
		ply:SetHull(-hull2, hull)
		ply:SetHullDuck(-hull2, hull)
		ply:SetViewOffset(vector_up)
		ply:SetViewOffsetDucked(vector_up)
	end
end

local CurTime = CurTime

hook.Add("PreCleanupMap","VSEM_VSTAT",function()
	for i, ply in player.Iterator() do
		hg.FakeUp(ply)
	end
end)

hook.Add("PlayerSpawn", "!!!!!!", function() if OverrideSpawn then return false end end)
hook.Add("PlayerSpawn", "z", function() if OverrideSpawn then return false end end)
hook.Add("Player Spawn", "!!!!!!", function() if OverrideSpawn then return false end end)
hook.Add("Player Spawn", "z", function() if OverrideSpawn then return false end end)

util.AddNetworkString("Override Spawn")
function hg.OverrideSpawn(ply)
	net.Start("Override Spawn")
	net.WriteEntity(ply)
	net.Broadcast()
end

local vecZero = Vector(0, 0, 0)
local tr = {
	filter = {}
}

hook.Add("Should Fake Up","speedhuy",function(ply)
	if IsValid(ply.FakeRagdoll) then
		if hg.IsRagFast(ply.FakeRagdoll) then return false end
		if (ply.organism.stun - CurTime()) > 0 then return false end
		if (ply.organism.lightstun - CurTime()) > 0 then return false end
		if bit.band(ply.FakeRagdoll:GetFlags(),FL_DISSOLVING) == FL_DISSOLVING then return false end
	end
end)

hook.Add("Player Spawn", "fuckingremoveragdoll", function(ply)
	local ragdoll = ply:GetNWEntity("FakeRagdoll")
	
	if IsValid(ragdoll) then
		ragdoll:SetNWEntity("ply", NULL)
	end

	ply:SetNWEntity("FakeRagdoll", NULL)
	ply:SetNWEntity("RagdollDeath", NULL)
end)

hook.Add("CanControlFake","stunnednocontrol",function(ply,rag)
	if (ply.organism.stun - CurTime()) > 0 then return false end
end)

local getUpStandView = Vector(0, 0, 64)
local getUpDuckView = Vector(0, 0, 38)

local function setGetUpHull(ply, crouchOnly)
	ply:SetHull(getUpMins, crouchOnly and getUpDuckMaxs or getUpStandMaxs)
	ply:SetHullDuck(getUpMins, getUpDuckMaxs)
	ply:SetViewOffset(crouchOnly and getUpDuckView or getUpStandView)
	ply:SetViewOffsetDucked(getUpDuckView)
	if crouchOnly then
		ply:SetCollisionBounds(getUpMins, getUpDuckMaxs)
		ply:SetCurrentViewOffset(getUpDuckView)
	end
end

hook.Add("Move", "hg-getup-crouch", function(ply, mv)
	local crouch = ply.getUpCrouch
	if not crouch then return end
	if not ply:Alive() or IsValid(ply.FakeRagdoll) then
		ply.getUpCrouch = nil
		return
	end

	if crouch.mustCrouch and ply:Crouching() then
		setGetUpHull(ply, false)
		crouch.mustCrouch = false
	end

	if not crouch.mustCrouch then
		if not IsValid(ply.OldRagdoll) then
			ply.getUpCrouch = nil
		elseif not ply:KeyDown(IN_DUCK) then
			mv:RemoveKeys(IN_DUCK)
		end
		return
	end

	local mins, maxs = ply:GetHull()
	if mins ~= getUpMins or maxs ~= getUpDuckMaxs then setGetUpHull(ply, true) end
	if not crouch.started then
		mv:SetOldButtons(bit.band(mv:GetOldButtons(), bit.bnot(IN_DUCK)))
		crouch.started = true
	end
	mv:SetButtons(bit.bor(mv:GetButtons(), IN_DUCK))
end)

function hg.FakeUp(ply, forced, instant)
	local ragdoll = ply.FakeRagdoll
	
	if !IsValid(ragdoll) then return end

	if ragdoll.welds then
		if ply:InVehicle() then
			local veh = ply:GetVehicle()
			hg.leaveveh = true
			ply:ExitVehicle()
		end

		//ragdoll.removingwelds = true
		//for i, weld in pairs(ragdoll.welds) do
		//	if IsValid(weld) then weld:Remove() end
		//end
		//
		//ragdoll.welds = nil
		//ragdoll.removingwelds = nil
		//ragdoll:SetParent()
		
		--table.RemoveByValue(veh.rags, ragdoll)
	end

	if ply:InVehicle() then forced = true end
	//if ply:InVehicle() and ply:GetVehicle():WaterLevel() >= 3 then return end
	if not forced and (not IsValid(ply.FakeRagdoll) or not ply:Alive() or hook_Run("Should Fake Up", ply) ~= nil) then return false end
	ply.fakecd = CurTime() + 2

	if ply:InVehicle() then
		return
	end

	local pelvis = ragdoll:LookupBone("ValveBiped.Bip01_Pelvis")
	local matrix = pelvis and ragdoll:GetBoneMatrix(pelvis)
	local pos = matrix and matrix:GetTranslation() or ragdoll:GetPos()
	local mustCrouch = false
	local switchingSeat = forced and instant and ply.switchingseat and ragdoll.welds
	if not switchingSeat then
		pos, mustCrouch = hg.GetUpPos(ply, pos)
		if not pos then return false end
	end

	hook_Run("Fake Up", ply, ragdoll)

	ply.FakeRagdollOld = ragdoll
	ply.OldRagdoll = ragdoll
	ply:SetNWEntity("FakeRagdollOld", ragdoll)
	ply.FakeRagdoll = nil
	
	if IsValid(ragdoll) and ragdoll:IsOnFire() then
		timer.Simple(0.1,function()
			--ply.fires = ragdoll.fires
			--ply:Ignite(30 * ((ply.shouldburn or 0) + 1),16)
			if ragdoll.fires then
				for fire, pos in pairs(ragdoll.fires) do
					fire:Remove()
					local fire = CreateVFire(ply, ply:GetPos(), vector_up, 50, ply)
				end
			end
		end)--]]
	end	

	if IsValid(ragdoll) and ragdoll.welds then
		for i, weld in pairs(ragdoll.welds) do
			if IsValid(weld) then weld:Remove() end
		end

		ragdoll.welds = nil
	end

	OverrideSpawn = true
	local hp, armor = ply:Health(), ply:Armor()
	local ang, wep = ply:EyeAngles(), ply:GetActiveWeapon()
	hg.OverrideSpawn(ply)
	ply:Spawn()
	ply.getUpCrouch = not switchingSeat and {mustCrouch = mustCrouch} or nil
	setGetUpHull(ply, mustCrouch)
	ply:SetPos(pos)
	ply:SetRenderMode(RENDERMODE_NORMAL)
	ply.LastFakeUp = CurTime()
	ply:DrawWorldModel(true)
	ply:SetHealth(hp)
	ply:SetArmor(armor)
	ply:SetEyeAngles(ang)
	if IsValid(wep) then ply:SelectWeapon(wep:GetClass()) else ply:SelectWeapon("weapon_hands_sh") end
	
	if IsValid(ragdoll) and ragdoll.rope_attach then
		ply:PickupWeapon(ragdoll.rope_attach)
		ragdoll.rope_attach = nil
	end

	OverrideSpawn = nil

	if IsValid(ragdoll) then
		local phys = ragdoll:GetPhysicsObject()
		ply:SetVelocity(-ply:GetVelocity() + (IsValid(phys) and phys:GetVelocity() or vecZero)) --как это работает б**н
		--hg.SetFreemove(ply, true)

		ragdoll.override = true
		
		NET_Up(ply)

		if not instant then
			ply:SetRenderMode(RENDERMODE_NORMAL)
			--ply:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
			--ply:SetSolidFlags(bit.bor(ply:GetSolidFlags(), FSOLID_NOT_SOLID, FSOLID_TRIGGER, FSOLID_USE_TRIGGER_BOUNDS))
			ply:DrawShadow(false)

			timer.Create("faking_up"..ply:EntIndex(), 1, 1, function()
				if IsValid(ragdoll) then
					ragdoll:Remove()
				end

				ply:SetNWEntity("FakeRagdoll",NULL)

				ply:DrawShadow(true)
				ply:SetRenderMode(RENDERMODE_NORMAL)
				ply:SetCollisionGroup(COLLISION_GROUP_PLAYER)

				--ply:SetSolidFlags(bit.band(ply:GetSolidFlags(), bit.bnot(FSOLID_NOT_SOLID), bit.bnot(FSOLID_TRIGGER), bit.bnot(FSOLID_USE_TRIGGER_BOUNDS)))
				hg.ragdollFake[ply] = nil
				ply:SetMoveType(MOVETYPE_WALK)
			end)
		else
			ply:DrawShadow(true)
			ply:SetRenderMode(RENDERMODE_NORMAL)
			ply:SetCollisionGroup(ply.switchingseat and COLLISION_GROUP_IN_VEHICLE or COLLISION_GROUP_PLAYER)
			ply:SetMoveType(ply.switchingseat and MOVETYPE_NONE or MOVETYPE_WALK)
			
			--ply:SetSolidFlags(bit.band(ply:GetSolidFlags(), bit.bnot(FSOLID_NOT_SOLID), bit.bnot(FSOLID_TRIGGER), bit.bnot(FSOLID_USE_TRIGGER_BOUNDS)))
			hg.ragdollFake[ply] = nil
			NET_Up(ply)
			ply:SetNWEntity("FakeRagdoll",NULL)

			if IsValid(ragdoll) then
				ragdoll:Remove()
			end
		end
	end

	if IsValid(ragdoll) then ragdoll:SetNWEntity("ply", NULL) end
	if ply.oldCanUseFlashlight and not ply:CanUseFlashlight() then ply:AllowFlashlight(true) end

	return true
end

function hg.GetCurrentCharacter(ply)
	if not IsValid(ply) then return false end
	local rag = IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or IsValid(ply:GetNWEntity("FakeRagdoll",NULL)) and ply:GetNWEntity("FakeRagdoll",NULL)
	return (IsValid(rag) and rag) or ply
end

hook.Add("PlayerDisconnected", "Fake", function(ply) hg.ragdollFake[ply] = nil end)
hook.Add("PlayerFootstep", "CustomFootstep", function(ply) if IsValid(ply.FakeRagdoll) then return true end end)
function hg.RagdollOwner(ragdoll)
	if not IsValid(ragdoll) then return end
	local ply = ragdoll.ply
	return IsValid(ply) and ply.FakeRagdoll == ragdoll and ply
end

function hg.RagdollCarDetach(ragdoll,ply,veh)
	if ragdoll then
		ply:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
		--ply:SetSolidFlags(bit.bor(ply:GetSolidFlags(), FSOLID_NOT_SOLID, FSOLID_TRIGGER, FSOLID_USE_TRIGGER_BOUNDS))
		ragdoll.removingwelds = true

		if ragdoll.welds then
			for i, weld in pairs(ragdoll.welds) do
				if IsValid(weld) then weld:Remove() end
			end
		end
		
		ragdoll.welds = nil
		ragdoll.removingwelds = nil
		ragdoll:SetParent()

		local fast = hg.IsRagFast(ragdoll)

		if fast then
			ragdoll:GetPhysicsObject():ApplyForceCenter(ragdoll:GetVelocity():GetNormalized() * 10000)
			ragdoll:GetPhysicsObject():ApplyForceCenter(vector_up * 10000)

			if IsValid(veh) then
				veh:EmitSound("zbattle/glass_shatter.ogg")
			end
		end
	else
		ply:SetCollisionGroup(COLLISION_GROUP_PLAYER)
		--ply:SetSolidFlags(bit.band(ply:GetSolidFlags(), bit.bnot(FSOLID_NOT_SOLID), bit.bnot(FSOLID_TRIGGER), bit.bnot(FSOLID_USE_TRIGGER_BOUNDS)))
	end
end

function hg.IsRagFast(ragdoll)
	return IsValid(ragdoll) and ragdoll:GetVelocity():Length() > 200
end

hook.Add("PlayerDisconnected", "hg-killniers", function(ply)
	if ply:Alive() then
		ply:Kill()
		local ragdoll = ply:GetNWEntity("RagdollDeath")
		if IsValid(ragdoll) then
			local newOrg = hg.organism.Add(ragdoll)
			table.Merge(newOrg,ply.organism)
			newOrg.alive = false
			newOrg.owner = ragdoll
			ragdoll:CallOnRemove("organism", hg.organism.Remove, ragdoll)
		end
		hg.organism.Clear(ply.organism)
	end
end)

function hg.RemoveDeadBodies(veh)
	local anydeadbodies = false

	if veh.rags then
		for i, ragdoll in pairs(veh.rags) do
			if ragdoll.organism and ragdoll.organism.isPly then continue end
			ragdoll.removingwelds = true
			if ragdoll.welds then
				for i, weld in pairs(ragdoll.welds) do
					if IsValid(weld) then weld:Remove() end
				end

				ragdoll.welds = nil
			end
			ragdoll.removingwelds = nil

			anydeadbodies = true
		end
	end

	return anydeadbodies
end

hook.Add("Glide_CanSwitchSeat", "letsslowdownalittle", function(ply, seat)
	if ply.lastswitched and ply.lastswitched > CurTime() then return false end

	ply.lastswitched = CurTime() + 1.5
end)

hook.Add("CanPlayerEnterVehicle","fake_enterveh",function(ply, veh)
	if hg.RemoveDeadBodies(veh) then return false end
	
	local parent = veh:GetParent()
	if IsValid(parent) and parent:GetVelocity():LengthSqr() > 256 * 256 and !ply.switchingseat then return false end
	
	return true//not IsValid(ply.FakeRagdoll)// or IsValid(ply.wasveh)
end)

hook.Add("PlayerEnteredVehicle","allowweapons",function(ply,veh,role)
	if ply.getUpCrouch then
		if ply.getUpCrouch.mustCrouch then setGetUpHull(ply, false) end
		ply.getUpCrouch = nil
	end
	ply:SetAllowWeaponsInVehicle(true)
	if hg.NoFakeInCar(veh) then return end
	local resetView = not needsSeatPoseCorrection(veh)
	if resetView then ply:SetEyeAngles(angle_zero) end
	//local veh2 = veh:GetParent()

	timer.Create("EnterVehicleRag"..ply:EntIndex(), (veh:GetVehicleClass() == "Pod") and 0.5 or 1, 1, function()
		if not IsValid(ply) or not IsValid(veh) or ply:GetVehicle() ~= veh then return end
		if resetView then ply:SetEyeAngles(angle_zero) end
		hg.Fake(ply, nil, nil, true)
		
		ply:SetCollisionGroup(COLLISION_GROUP_PLAYER)
		--ply:SetSolidFlags(bit.band(ply:GetSolidFlags(), bit.bnot(FSOLID_NOT_SOLID), bit.bnot(FSOLID_TRIGGER), bit.bnot(FSOLID_USE_TRIGGER_BOUNDS)))
	end)

	if (role != 0) or (veh:GetClass() == "prop_vehicle_prisoner_pod") then
		ply:SetAllowWeaponsInVehicle(true)
	else
		ply:SetAllowWeaponsInVehicle(true)
	end
end)

hook.Add("HG_OnWakeOtrub", "enterveh", function(ply)
	//if Glide and IsValid(ply.glideveh) then
	//	Glide.ActivateInput(ply, ply.glideveh, ply.seat)
	//	
	//end
	//if IsValid(ply.wasveh) then
	//	ply:EnterVehicle(ply.wasveh)
	//	ply.wasveh = nil
	//end
end)

hook.Add("HG_OnOtrub", "leaveveh", function(ply)
	if ply:InVehicle() then
		local veh = ply:GetVehicle()
		
		//if Glide and veh.IsGlideVehicle then
		//	Glide.DeactivateInput(ply)
		//	ply.glideveh = veh
		//	ply.seat = ply:GlideGetSeatIndex()
		//end
		//ply.wasveh = veh
		//hg.leaveveh = true
		//ply:ExitVehicle()
	end
end)

hook.Add("PlayerLeaveVehicle","allowweapons",function(ply,veh)
	ply:SetAllowWeaponsInVehicle(false)

	if timer.Exists("EnterVehicleRag"..ply:EntIndex()) then
		timer.Remove("EnterVehicleRag"..ply:EntIndex())
	end

	//if !hg.fallfromveh then
	//	hg.FakeUp(ply, true)
	//end
	local ragdoll = ply.FakeRagdoll
	
	if (ply.switchingseat) and ply:Alive() then
		hg.FakeUp(ply, true, ply.switchingseat)
	else
		hg.RagdollCarDetach(ragdoll,ply,veh)
	end

	hg.fallfromveh = nil
end)

/*
local PLAYER = FindMetaTable("Player")

hg.ExitVehicle = hg.ExitVehicle or PLAYER.ExitVehicle

function PLAYER:ExitVehicle()
	//if hg.leaveveh then hg.ExitVehicle(self) hg.leaveveh = nil end
	hg.ExitVehicle(self)
end
*/

hook.Add("CanExitVehicle","huyhuy",function(ply, veh)
	//return false
end)

local getUpOffsets = hg.spiralGrid(2)
table.insert(getUpOffsets, 1, {0, 0})
local getUpFootprint = Vector(getUpDuckMaxs.x, getUpDuckMaxs.y, getUpMins.z + 1)
local getUpDrop = vector_up * (getUpDuckMaxs.z - getUpMins.z)

function hg.GetUpPos(ply, pelvisPos)
	if not IsValid(ply) or not util.IsInWorld(pelvisPos) then return end

	local trace = getUpTrace(ply)

	for i, offset in ipairs(getUpOffsets) do
		local center = pelvisPos + Vector(offset[1] * getUpDuckMaxs.x / 2, offset[2] * getUpDuckMaxs.y / 2, 0)
		trace.start, trace.endpos = pelvisPos, center
		if i > 1 and not isGetUpTraceClear(util.TraceLine(trace)) then continue end

		trace.start, trace.endpos = center, center - getUpDrop
		trace.mins, trace.maxs = getUpMins, getUpFootprint
		local ground = util.TraceHull(trace)
		if ground.StartSolid or ground.AllSolid then continue end

		local feet = ground.Hit and ground.HitPos or center - getUpDuckCenter
		if fitsGetUpHull(trace, feet, getUpStandMaxs) then return feet, false end
		if fitsGetUpHull(trace, feet, getUpDuckMaxs) then return feet, true end
	end
end
/*
local ent = Entity(1)
local ragdoll = ents.Create("prop_ragdoll")
ragdoll.Appearance = ent.Appearance
ragdoll:SetModel(ent:GetModel())
ragdoll:SetPos(ent:GetPos())
ragdoll:Spawn()
ragdoll:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
ent:SetRenderMode(RENDERMODE_NONE)
ent:SetNWEntity("huy",ragdoll)
ApplyAppearanceRagdoll(ent,ragdoll)
hook.Add("Think","ragdollShittt",function()
	local ragbonecount = ragdoll:GetBoneCount()
	for i = 0, ragbonecount - 1 do
		local bonename = ragdoll:GetBoneName(i)
		local boneent = ent:LookupBone(bonename)
		--[[ for _,name in ipairs(boneDamage) do
			if name==bonename and gotdamaged==true then return end
		end]]
		if boneent then
			local bonepos,boneang = ent:GetBonePosition(ent:TranslatePhysBoneToBone(i))
			if bonepos and boneang then
				local bonerag = ragdoll:LookupBone(bonename)
				if bonerag then
					if bonerag == 0 then bonepos = ent:GetPos() end
					local physobj = ragdoll:GetPhysicsObjectNum(bonerag)
					if IsValid(physobj) then
						local p = {}
						p.secondstoarrive = 0.01
						p.pos = bonepos
						p.angle = boneang
						p.maxangular = 650
						p.maxangulardamp = 500
						p.maxspeed = 45
						p.maxspeeddamp = 35
						p.teleportdistance = 0

						physobj:Wake()
						physobj:ComputeShadowControl(p)
					end
				end
			end
		end
	end
end)
*/
--[[local ents_FindInSphere = ents.FindInSphere
local sphereRadius = 25
hook.Add("Move","PushAwayRagdolls",function(ply, mv)
	do return end
	if not ply:Alive() or not hg.GetCurrentCharacter(ply):IsPlayer() then return end
    local sphereCenter = ply:GetPos()
    local entities = ents_FindInSphere(sphereCenter, sphereRadius)

    for _, ent in ipairs(entities) do
		if ent:GetCollisionGroup() == COLLISION_GROUP_WEAPON then
			for i = 0, ent:GetPhysicsObjectCount() - 1 do
				local physObj = ent:GetPhysicsObjectNum(i)
				local limbPos = physObj:GetPos()

				local pushDir = (limbPos - sphereCenter):GetNormalized()
				if limbPos:Distance(sphereCenter) < sphereRadius then
					physObj:ApplyForceCenter(pushDir * math.min(ply:GetVelocity():Length()/3,200) *  (physObj:GetMass()/5))
				end
				--ply:SetVelocity(-pushDir * 2)
			end
		end

		if not ent:IsRagdoll() then continue end
		ent.pushCooldown = ent.pushCooldown or 0
		if ent.pushCooldown < CurTime() then
			if ply:GetVelocity():Length() > 200 then
				--print(ply:EyeAngles()[1])
				if math.random(1,ply:EyeAngles()[1] < 20 and 3 or 10) == 2 then
					hg.LightStunPlayer(ply,2)
				else
					--ply:SetVelocity(-ply:GetVelocity())
					ply:SetVelocity(-ply:GetVelocity()*0.5)
				end
			end
		end
		ent.pushCooldown = CurTime() + 0.5
    end
end)]]

local mRandom = math.random
hook.Add("Ragdoll Collide", "FallSounds", function(rag, data)
	if not IsValid(rag) then return end
	if not data.HitEntity:IsWorld() then return end
	if data.OurOldVelocity:LengthSqr() < 165000 or (rag.NextSND or 0) > data.DeltaTime then return end
	rag:EmitSound("player/falling_foley/fall_foley"..mRandom(13)..".wav", 60, mRandom(95, 115), 1, CHAN_AUTO)
	if mRandom(3) == 2 then
		rag:EmitSound("physics/flesh/flesh_impact_hard"..mRandom(6)..".wav", 55, mRandom(85, 105), 1, CHAN_AUTO)
	end

	--[[local ply = rag:GetNWEntity("ply")
	if IsValid(ply) and ply:Alive() and not ply.organism.otrub then
		local mul = math.Clamp(data.OurOldVelocity:LengthSqr() / 240000, 0.25, 1.2)
		ply:ViewPunch(AngleRand(-20 * mul, 20 * mul))
	end]]

	rag.NextSND = data.DeltaTime + 1
end)

local hg_shitty_fake = CreateConVar("hg_shitty_fake", "1", FCVAR_ARCHIVE + FCVAR_NOTIFY, "enable shitty fake", 0, 1)
SetGlobalBool("hg_shitty_fake", hg_shitty_fake:GetBool())
cvars.AddChangeCallback("hg_shitty_fake", function(convar_name, value_old, value_new)
	SetGlobalBool("hg_shitty_fake", hg_shitty_fake:GetBool())
end)