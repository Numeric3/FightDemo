; #INDEX# =======================================================================================================================
; Title .........: Nova Arena - a fighting game on the Nova engine
; AutoIt Version : 3.3.16.1
; Language ......: English
; Description ...: Two fighters, one screen, best of three rounds. Written as an
;                  exercise for the engine: sprite sheets with _Nova_ImagePart,
;                  rotation for the knock-down and the sparks, a tile map used as
;                  collision, bodies with gravity, particles, camera shake, sound
;                  with pitch and pan, a saved career, and /check to prove it.
; Author(s) .....: Numeric1
; License .......: MIT - the engine licence applies to this demo too
; ===============================================================================================================================
#include "..\Nova\Nova.au3"


; #CURRENT# =====================================================================================================================
;Draw
;Update
; ===============================================================================================================================

; #INTERNAL# ====================================================================================================================
;__Fight_ApresManche
;__Fight_Banniere
;__Fight_Camera
;__Fight_Couleur
;__Fight_Degat
;__Fight_Draw
;__Fight_Driver
;__Fight_Ecran
;__Fight_FinManche
;__Fight_Hud
;__Fight_Ia
;__Fight_Intents
;__Fight_Ko
;__Fight_Ombre
;__Fight_Pan
;__Fight_Portee
;__Fight_Pose
;__Fight_Separate
;__Fight_SparkAdd
;__Fight_SparkDraw
;__Fight_SparkUpdate
;__Fight_Step
; ===============================================================================================================================

; --- what the game looks like --------------------------------------------------
Global Const $g_iSOL = 448 ; the top of the floor tiles, where the feet rest
Global Const $g_iSPRW = 96 ; a 48x64 frame, drawn twice as big
Global Const $g_iSPRH = 128
Global Const $g_iBODYW = 44 ; the hurtbox is narrower than the drawing
Global Const $g_iBODYH = 120
Global Const $g_iEcart = 62 ; two fighters cannot share this much of the mat
Global Const $g_iMurG = 64 ; the solid tile column on the left, in pixels
Global Const $g_iMurD = 852 ; 960 - 64 - hurtbox width
Global Const $g_iGrav = 2000
Global Const $g_iChute = 1200 ; terminal velocity
Global Const $g_iSaut = 640 ; upward speed at take-off, so the apex is about 102 px
Global Const $g_iAvant = 210 ; walk toward the opponent, px/s
Global Const $g_iArriere = 150 ; walk away, px/s
Global Const $g_iPasRound = 3600 ; 60 s at 60 logic steps per second

; --- the two attacks -----------------------------------------------------------
; columns: unused, startup, active, recovery, damage, reach, knockback,
;          hitstun, hit-stop, hitbox top offset from the body top
Global Const $g_aAtq[3][10] = [[0, 0, 0, 0, 0, 0, 0, 0, 0, 0], _
		[0, 4, 4, 9, 6, 60, 170, 12, 3, 30], _
		[0, 7, 5, 15, 12, 78, 340, 20, 5, 58]]
Global Const $g_iA_DEM = 1, $g_iA_ACT = 2, $g_iA_FIN = 3, $g_iA_DGT = 4
Global Const $g_iA_PORT = 5, $g_iA_REP = 6, $g_iA_ETOURDI = 7, $g_iA_STOP = 8, $g_iA_HAUT = 9
Global Const $g_iA_BOITE = 46 ; hitbox height, the same for both attacks

; --- one row per fighter -------------------------------------------------------
Global Const $g_iF_ETAT = 0 ; 0 guard, 1 step, 2 attack, 3 block, 4 stunned, 5 down
Global Const $g_iF_MONTRE = 1 ; steps spent in the current state
Global Const $g_iF_ATQ = 2 ; 1 direct, 2 sweep
Global Const $g_iF_FAIT = 3 ; this swing has already landed
Global Const $g_iF_VIE = 4 ; 0 to 100
Global Const $g_iF_FACE = 5 ; 1 looks right, 0 looks left
Global Const $g_iF_PAS = 6 ; walk cycle counter
Global Const $g_iF_STOP = 7 ; hit-stop: the fighter is frozen for that many steps
Global Const $g_iF_BLOC = 8 ; cpu: steps it intends to keep its guard up
Global Const $g_iF_COOL = 9 ; cpu: steps before it swings again
Global Const $g_iF_MANCHE = 10 ; rounds taken
Global Const $g_iF_FRAPPE = 11 ; hits landed, only read by the bilan
Global Const $g_iF_SAUT = 12 ; 1 while in the air, for the shadow
Global Const $g_iF_DUREE = 13 ; how long the current state lasts
Global Const $g_iF_TAILLE = 14
Global $g_a1[$g_iF_TAILLE], $g_a2[$g_iF_TAILLE]
Global $g_b1, $g_b2 ; the two physics bodies

; --- what the engine hands back -----------------------------------------------
Global $g_hArena = 0, $g_hRuby = 0, $g_hJade = 0, $g_hSpark = 0, $g_hRing = 0, $g_hShadow = 0
Global $g_sWhoosh = "", $g_sHit = "", $g_sHitForte = "", $g_sBloc = ""
Global $g_sKo = "", $g_sCloche = "", $g_sAcclame = ""
Global $g_iMap = 0 ; the collision map, 0 until _Nova_TileCreate answers

; --- what the game remembers ---------------------------------------------------
Global $g_iEtat = 0 ; 0 title, 1 round intro, 2 fighting, 3 round over, 4 match over
Global $g_iMontre = 0 ; steps left in the current screen
Global $g_iManche = 1
Global $g_iTemps = $g_iPasRound
Global $g_iVictoire = 0 ; 0 none, 1 the player, 2 the cpu
Global $g_iSecousse = 0 ; camera shake, in pixels
Global $g_iAnneau = 0 ; steps left of the knock-out ring
Global $g_fRingX = 480 ; where that ring is centred, the loser of the round
Global $g_aSpark[8][6] ; alive, x, y, steps left, steps at start, angle
Global $g_iCarriereG = 0, $g_iCarriereP = 0 ; the saved record

; --- what the two fighters want this step -------------------------------------
Global $g_iMove[2], $g_bPunch[2], $g_bKick[2], $g_bBlock[2], $g_bJump[2]

; --- the scripted gate ---------------------------------------------------------
Global $g_Check = 0, $g_Limite = 0, $g_CaptureFaite = -1 ; -1 = capture not tried yet
Global $g_iPas = 0 ; logic steps taken, the clock the scripted gate reads

; #FUNCTION# ====================================================================================================================
; Name...........: Update
; Description ...: One logic step: read the keys, move both fighters, land hits, run the round.
; Syntax.........: Update($fDT)
; Parameters ....: $fDT - seconds elapsed since the last logic step
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: $g_iEtat decides which rules run, so the four screens share one loop.
;                  Everything is counted in steps, never in seconds read from the clock,
;                  which is what makes the same frame come out twice.
; Related .......: Draw
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func Update($fDT)
	$g_iPas += 1
	If $g_Check Then __Fight_Driver()
	If _Nova_KeyHit($NOVA_VK_ESCAPE) Then _Nova_Quit()
	_Nova_PadPoll()
	__Fight_Intents()

	Switch $g_iEtat
		Case 0 ; the title screen waits for a key, a click or START
			If _Nova_KeyHit($NOVA_VK_ENTER) Or _Nova_KeyHit($NOVA_VK_SPACE) Or _Nova_MouseHit(1) Or _Nova_PadHit(0, 5) Then _
					__Fight_NouveauMatch()
		Case 1 ; round intro: the banner, then the bell
			$g_iMontre -= 1
			If $g_iMontre = 40 Then _Nova_SoundPlay($g_sCloche)
			If $g_iMontre <= 0 Then $g_iEtat = 2
		Case 2 ; the fight itself
			$g_iTemps -= 1
			__Fight_Step($g_a1, $g_b1, 0, $fDT, _Nova_BodyCenterX($g_b2))
			__Fight_Step($g_a2, $g_b2, 1, $fDT, _Nova_BodyCenterX($g_b1))
			__Fight_Separate()
			__Fight_Portee(0, $g_a1, $g_b1, $g_a2, $g_b2)
			__Fight_Portee(1, $g_a2, $g_b2, $g_a1, $g_b1)
			__Fight_FinManche()
		Case 3 ; round over: the physics still runs, so the loser finishes falling
			$g_iMontre -= 1
			__Fight_Step($g_a1, $g_b1, 0, $fDT, _Nova_BodyCenterX($g_b2))
			__Fight_Step($g_a2, $g_b2, 1, $fDT, _Nova_BodyCenterX($g_b1))
			__Fight_Separate()
			If $g_iMontre <= 0 Then __Fight_ApresManche()
		Case 4 ; match over
			$g_iMontre -= 1
			If $g_iMontre <= 0 And (_Nova_KeyHit($NOVA_VK_ENTER) Or _Nova_KeyHit($NOVA_VK_SPACE) Or _Nova_PadHit(0, 5)) Then
				$g_iEtat = 0
				_Nova_MusicPlay(@ScriptDir & "\assets\melody.wav", 1)
			EndIf
	EndSwitch

	__Fight_SparkUpdate($fDT)
	_Nova_ParticleUpdate($fDT)
	__Fight_Camera()
	If $g_iSecousse > 0 Then $g_iSecousse -= 1
	If $g_iAnneau > 0 Then $g_iAnneau -= 1
	If _Nova_KeyHit(0x52) Then $g_iEtat = 0 ; R goes back to the title

	; in check mode the capture is taken INSIDE the logic: _Nova_Capture replays the
	; scene on its own target, and the trigger is a step count, so the same frame is
	; captured on a 30 Hz laptop, on 144 Hz, on the 32-bit and on the 64-bit interpreter
	If $g_Check And $g_CaptureFaite < 0 And $g_iPas >= $g_Limite Then
		$g_CaptureFaite = _Nova_Capture(@ScriptDir & "\_arena.png")
		_Nova_Quit()
	EndIf
EndFunc   ;==>Update

; #FUNCTION# ====================================================================================================================
; Name...........: Draw
; Description ...: Paints one frame: the arena, the two fighters, the effects, the interface.
; Syntax.........: Draw()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The arena is drawn 16 pixels wider than the screen: the camera
;                  shakes on a hit, and a bitmap the exact size of the window would
;                  uncover the clear colour at the edges.
; Related .......: Update
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func Draw()
	_Nova_ClearColor(_Nova_RGB(8, 10, 18))
	_Nova_ImageScaled($g_hArena, -8, -8, 976, 556)

	__Fight_Ombre($g_b1, $g_a1)
	__Fight_Ombre($g_b2, $g_a2)
	__Fight_Draw($g_a1, $g_b1, $g_hRuby)
	__Fight_Draw($g_a2, $g_b2, $g_hJade)
	__Fight_SparkDraw()
	If $g_iAnneau > 0 Then
		Local $f = 1.0 - ($g_iAnneau / 40.0)
		Local $iD = Int(48 + $f * 260)
		_Nova_ImageScaled($g_hRing, $g_fRingX - $iD / 2, $g_iSOL - $iD / 2, $iD, $iD, 1.0 - $f * 0.75, 0, 0, $f * 90)
	EndIf
	_Nova_ParticleDraw()

	__Fight_Hud()
	__Fight_Ecran()
EndFunc   ;==>Draw

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Intents
; Description ...: Fills the five intent slots of both fighters for this step.
; Syntax.........: __Fight_Intents()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The player is read from the keyboard first, then the pad can
;                  overwrite it. The cpu answers through the same five slots, so
;                  __Fight_Step cannot tell a human from a machine.
; Related .......: __Fight_Step
;                  __Fight_Ia
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Intents()
	Local $i
	For $i = 0 To 1
		$g_iMove[$i] = 0
		$g_bPunch[$i] = 0
		$g_bKick[$i] = 0
		$g_bBlock[$i] = 0
		$g_bJump[$i] = 0
	Next
	If $g_iEtat <> 2 Then Return 0 ; only a fighting round takes orders

	; --- the player: arrows or A/D, J punch, K kick, L block, SPACE jump --------
	If _Nova_Key($NOVA_VK_LEFT) Or _Nova_Key(0x41) Then $g_iMove[0] -= 1
	If _Nova_Key($NOVA_VK_RIGHT) Or _Nova_Key(0x44) Then $g_iMove[0] += 1
	$g_bPunch[0] = _Nova_KeyHit(0x4A) Or _Nova_KeyHit(0x4E) ; J, or N on an AZERTY keyboard
	$g_bKick[0] = _Nova_KeyHit(0x4B) Or _Nova_KeyHit(0x4D) ; K, or M
	$g_bBlock[0] = _Nova_Key(0x4C) Or _Nova_Key($NOVA_VK_DOWN) ; L, or arrow down
	$g_bJump[0] = _Nova_KeyHit($NOVA_VK_SPACE) Or _Nova_KeyHit(0x55) Or _Nova_KeyHit($NOVA_VK_UP)

	; --- the same hand on a pad: left stick, A, X, B, START --------------------
	Local $fAxe = _Nova_PadAxis(0, 0)
	If $fAxe < -0.35 Then $g_iMove[0] = -1
	If $fAxe > 0.35 Then $g_iMove[0] = 1
	If _Nova_PadHit(0, 11) Then $g_bPunch[0] = 1 ; A
	If _Nova_PadHit(0, 13) Then $g_bKick[0] = 1 ; X
	If _Nova_PadDown(0, 12) Then $g_bBlock[0] = 1 ; B
	If _Nova_PadHit(0, 1) Then $g_bJump[0] = 1 ; stick up

	; --- the cpu ---------------------------------------------------------------
	__Fight_Ia()
EndFunc   ;==>__Fight_Intents

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Ia
; Description ...: The cpu fighter: it closes in, swings, and raises its guard.
; Syntax.........: __Fight_Ia()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: Every choice goes through _Nova_Random, seeded once per round,
;                  so a scripted run meets the same opponent twice. The guard
;                  chance grows with the round number, which is the whole difficulty curve.
; Related .......: __Fight_Intents
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Ia()
	Local $fD = _Nova_BodyCenterX($g_b1) - _Nova_BodyCenterX($g_b2)
	Local $fAbs = Abs($fD)
	Local $iVers = ($fD < 0 ? -1 : 1)
	If $g_a2[$g_iF_COOL] > 0 Then $g_a2[$g_iF_COOL] -= 1

	; a guard already raised stays raised, and nothing else is decided
	If $g_a2[$g_iF_BLOC] > 0 Then
		$g_a2[$g_iF_BLOC] -= 1
		$g_bBlock[1] = 1
		Return 1
	EndIf
	; read the swing coming in: the player has been in state 2 for a few steps already
	If $g_a1[$g_iF_ETAT] = 2 And $fAbs < 120 And _Nova_Random() < (0.20 + 0.08 * $g_iManche) Then
		$g_a2[$g_iF_BLOC] = 14
		$g_bBlock[1] = 1
		Return 1
	EndIf
	If $g_a2[$g_iF_COOL] = 0 And $fAbs < 92 And $g_a2[$g_iF_ETAT] <= 1 Then
		; the sweep reaches further and hurts more, so it comes rarer
		If _Nova_Random() < 0.62 Then
			$g_bPunch[1] = 1
		Else
			$g_bKick[1] = 1
		EndIf
		$g_a2[$g_iF_COOL] = 26 + _Nova_RandomInt(0, 28)
		Return 1
	EndIf
	If $fAbs > 82 Then
		$g_iMove[1] = $iVers
	ElseIf $fAbs < 46 And _Nova_Random() < 0.03 Then
		$g_iMove[1] = -$iVers ; too close for comfort, one step back
	EndIf
	If $g_a2[$g_iF_ETAT] <= 1 And _Nova_Random() < 0.010 Then $g_bJump[1] = 1
	Return 1
EndFunc   ;==>__Fight_Ia

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Step
; Description ...: One logic step for one fighter: state machine, then physics.
; Syntax.........: __Fight_Step(ByRef $a, ByRef $b, $i, $fDT, $fAdv)
; Parameters ....: ByRef $a - the fighter table
;                  ByRef $b - the physics body
;                  $i - 0 for the player, 1 for the cpu, to read its intents
;                  $fDT - seconds since the last logic step
;                  $fAdv - centre of the opponent, to decide which way to look
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: A fighter cannot choose while it is attacking or stunned, which
;                  is what makes a landed hit worth something: the recovery of an
;                  attack is longer than the stun it causes, so the attacker keeps the initiative.
; Related .......: _Nova_BodyStep
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Step(ByRef $a, ByRef $b, $i, $fDT, $fAdv)
	If $a[$g_iF_STOP] > 0 Then
		$a[$g_iF_STOP] -= 1 ; hit-stop: both fighters hold their frame, the impact is felt
		Return 0
	EndIf
	$a[$g_iF_MONTRE] += 1
	$a[$g_iF_PAS] += 1

	; --- the timed states end by themselves -------------------------------------
	If $a[$g_iF_ETAT] = 2 Or $a[$g_iF_ETAT] = 4 Then
		If $a[$g_iF_MONTRE] >= $a[$g_iF_DUREE] Then
			$a[$g_iF_ETAT] = 0
			$a[$g_iF_ATQ] = 0
			$a[$g_iF_FAIT] = 0
			$a[$g_iF_MONTRE] = 0
		EndIf
	ElseIf $a[$g_iF_ETAT] = 3 Then
		If $a[$g_iF_MONTRE] >= $a[$g_iF_DUREE] And Not $g_bBlock[$i] Then
			$a[$g_iF_ETAT] = 0
			$a[$g_iF_MONTRE] = 0
		EndIf
	ElseIf $a[$g_iF_ETAT] = 5 Then
		; down: nothing to decide, gravity finishes the fall
		_Nova_BodyStep($g_iMap, $b, $fDT, $g_iGrav, $g_iChute)
		$b[$NOVA_BODY_VX] = $b[$NOVA_BODY_VX] * 0.86
		$a[$g_iF_SAUT] = ($b[$NOVA_BODY_GROUND] ? 0 : 1)
		Return 1
	EndIf

	Local $bLibre = ($a[$g_iF_ETAT] = 0 Or $a[$g_iF_ETAT] = 1)
	Local $iDirFace = ($a[$g_iF_FACE] = 1 ? 1 : -1)
	If $bLibre Then $a[$g_iF_FACE] = ($fAdv > _Nova_BodyCenterX($b) ? 1 : 0)

	If $bLibre Then
		If $g_bPunch[$i] Or $g_bKick[$i] Then
			$a[$g_iF_ETAT] = 2
			$a[$g_iF_ATQ] = ($g_bPunch[$i] ? 1 : 2)
			$a[$g_iF_MONTRE] = 0
			$a[$g_iF_FAIT] = 0
			$a[$g_iF_DUREE] = $g_aAtq[$a[$g_iF_ATQ]][$g_iA_DEM] + $g_aAtq[$a[$g_iF_ATQ]][$g_iA_ACT] + _
					$g_aAtq[$a[$g_iF_ATQ]][$g_iA_FIN]
			If $b[$NOVA_BODY_GROUND] Then $b[$NOVA_BODY_VX] = 0 ; a swing roots you to the floor
			_Nova_SoundPitch($g_sWhoosh, ($a[$g_iF_ATQ] = 1 ? 1.35 : 0.75))
			_Nova_SoundPan($g_sWhoosh, __Fight_Pan(_Nova_BodyCenterX($b)))
			_Nova_SoundPlay($g_sWhoosh)
		ElseIf $g_bBlock[$i] And $b[$NOVA_BODY_GROUND] Then
			$a[$g_iF_ETAT] = 3
			$a[$g_iF_MONTRE] = 0
			$a[$g_iF_DUREE] = 0
			$b[$NOVA_BODY_VX] = 0
		ElseIf $g_bJump[$i] And $b[$NOVA_BODY_GROUND] Then
			$b[$NOVA_BODY_VY] = -$g_iSaut
			$b[$NOVA_BODY_GROUND] = 0
		EndIf
		; walking: toward the opponent is quicker than away, and only on the ground
		If $a[$g_iF_ETAT] <> 2 And $a[$g_iF_ETAT] <> 3 And $b[$NOVA_BODY_GROUND] Then
			If $g_iMove[$i] <> 0 Then
				$b[$NOVA_BODY_VX] = $g_iMove[$i] * ($g_iMove[$i] = $iDirFace ? $g_iAvant : $g_iArriere)
				$a[$g_iF_ETAT] = 1
			Else
				$b[$NOVA_BODY_VX] = 0
				$a[$g_iF_ETAT] = 0
			EndIf
		EndIf
	EndIf

	_Nova_BodyStep($g_iMap, $b, $fDT, $g_iGrav, $g_iChute)
	$a[$g_iF_SAUT] = ($b[$NOVA_BODY_GROUND] ? 0 : 1)
	Return 1
EndFunc   ;==>__Fight_Step

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Portee
; Description ...: Lands the swing of one attacker on one defender, if it reaches.
; Syntax.........: __Fight_Portee($i, ByRef $a, ByRef $b, ByRef $o, ByRef $bo)
; Parameters ....: $i - index of the attacker, only used for the bilan
;                  ByRef $a - the attacker table
;                  ByRef $b - the attacker body
;                  ByRef $o - the defender table
;                  ByRef $bo - the defender body
; Return values .: 1 when the swing connected, 0 otherwise.
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The box only exists during the active frames, and $g_iF_FAIT
;                  makes sure one swing cannot hit twice. A guard that faces the
;                  attacker turns the hit into one point of chip damage.
; Related .......: _Nova_BoxOverlap
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Portee($i, ByRef $a, ByRef $b, ByRef $o, ByRef $bo)
	If $a[$g_iF_ETAT] <> 2 Or $a[$g_iF_FAIT] Then Return 0
	Local $iAtq = $a[$g_iF_ATQ]
	If $a[$g_iF_MONTRE] <= $g_aAtq[$iAtq][$g_iA_DEM] Then Return 0
	If $a[$g_iF_MONTRE] > $g_aAtq[$iAtq][$g_iA_DEM] + $g_aAtq[$iAtq][$g_iA_ACT] Then Return 0

	Local $iPortee = $g_aAtq[$iAtq][$g_iA_PORT]
	Local $fX = ($a[$g_iF_FACE] = 1 ? _Nova_BodyCenterX($b) + 6 : _Nova_BodyCenterX($b) - 6 - $iPortee)
	Local $fY = $b[$NOVA_BODY_Y] + $g_aAtq[$iAtq][$g_iA_HAUT]
	If Not _Nova_BoxOverlap($fX, $fY, $iPortee, $g_iA_BOITE, $bo[$NOVA_BODY_X], $bo[$NOVA_BODY_Y], _
			$bo[$NOVA_BODY_W], $bo[$NOVA_BODY_H]) Then Return 0

	$a[$g_iF_FAIT] = 1
	$a[$g_iF_FRAPPE] += 1
	Local $fContact = _Nova_BodyCenterX($bo)
	Local $iFace = ($a[$g_iF_FACE] = 1 ? 1 : -1)
	Local $bGarde = ($o[$g_iF_ETAT] = 3 And $o[$g_iF_FACE] <> $a[$g_iF_FACE]) ? 1 : 0

	If $bGarde Then
		$o[$g_iF_VIE] -= ($iAtq = 2 ? 2 : 1) ; chip damage, and it never finishes a round
		$o[$g_iF_MONTRE] = 0
		$o[$g_iF_DUREE] = 8 ; the guard holds for eight more steps even if the key is released
		$bo[$NOVA_BODY_VX] = $iFace * 90
		$bo[$NOVA_BODY_X] += $iFace * 3
		__Fight_SparkAdd($fContact - $iFace * 10, $fY + 18, 10)
		_Nova_SoundPlay($g_sBloc)
		$g_iSecousse = 3
	Else
		Local $iDgt = $g_aAtq[$iAtq][$g_iA_DGT]
		$o[$g_iF_VIE] -= $iDgt
		$o[$g_iF_ETAT] = 4
		$o[$g_iF_MONTRE] = 0
		$o[$g_iF_DUREE] = $g_aAtq[$iAtq][$g_iA_ETOURDI]
		$o[$g_iF_ATQ] = 0
		$bo[$NOVA_BODY_VX] = $iFace * $g_aAtq[$iAtq][$g_iA_REP]
		If Not $bo[$NOVA_BODY_GROUND] Then $bo[$NOVA_BODY_VY] -= 120
		$a[$g_iF_STOP] = $g_aAtq[$iAtq][$g_iA_STOP]
		$o[$g_iF_STOP] = $g_aAtq[$iAtq][$g_iA_STOP]
		__Fight_SparkAdd($fContact - $iFace * 12, $fY + 20, 14)
		_Nova_ParticleEmit($fContact, $fY + 24, 14, _Nova_RGB(255, 214, 120), 220, 0.45, 4, 620)
		_Nova_SoundPan($g_sHit, __Fight_Pan($fContact))
		_Nova_SoundPan($g_sHitForte, __Fight_Pan($fContact))
		_Nova_SoundPlay(($iAtq = 1 ? $g_sHit : $g_sHitForte))
		$g_iSecousse = ($iAtq = 1 ? 5 : 9)
	EndIf
	If $o[$g_iF_VIE] < 0 Then $o[$g_iF_VIE] = 0
	Return 1
EndFunc   ;==>__Fight_Portee

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Separate
; Description ...: Pushes the two bodies apart while their hurtboxes overlap.
; Syntax.........: __Fight_Separate()
; Parameters ....: 
; Return values .: 1 when a push happened.
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: Two fighters cannot occupy the same mat: the push is shared, then
;                  clamped to the walls, so a fighter cornered by the wall is the one that moves.
; Related .......: _Nova_BoxOverlap
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Separate()
	If Not _Nova_BoxOverlap($g_b1[$NOVA_BODY_X], $g_b1[$NOVA_BODY_Y], $g_b1[$NOVA_BODY_W], $g_b1[$NOVA_BODY_H], _
			$g_b2[$NOVA_BODY_X], $g_b2[$NOVA_BODY_Y], $g_b2[$NOVA_BODY_W], $g_b2[$NOVA_BODY_H]) Then Return 0
	Local $fD = _Nova_BodyCenterX($g_b2) - _Nova_BodyCenterX($g_b1)
	Local $iSigne = ($fD >= 0 ? 1 : -1)
	Local $fRecouvre = $g_iEcart - Abs($fD)
	If $fRecouvre <= 0 Then Return 0 ; one above the other: a jump-over is legal
	Local $fMoitie = $fRecouvre / 2 + 1
	$g_b1[$NOVA_BODY_X] = _Nova_Clamp($g_b1[$NOVA_BODY_X] - $iSigne * $fMoitie, $g_iMurG, $g_iMurD)
	$g_b2[$NOVA_BODY_X] = _Nova_Clamp($g_b2[$NOVA_BODY_X] + $iSigne * $fMoitie, $g_iMurG, $g_iMurD)
	Return 1
EndFunc   ;==>__Fight_Separate

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_FinManche
; Description ...: Ends the round when a bar is empty or the clock has run out.
; Syntax.........: __Fight_FinManche()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: At time up the fuller bar takes the round; two identical bars
;                  leave the round to nobody, which the pips on the interface show honestly.
; Related .......: __Fight_ApresManche
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_FinManche()
	Local $iV1 = $g_a1[$g_iF_VIE], $iV2 = $g_a2[$g_iF_VIE]
	If $iV1 > 0 And $iV2 > 0 And $g_iTemps > 0 Then Return 0
	$g_iVictoire = 0
	If $iV2 <= 0 Then $g_iVictoire = 1
	If $iV1 <= 0 Then $g_iVictoire = 2
	If $g_iVictoire = 0 Then
		If $iV2 < $iV1 Then
			$g_iVictoire = 1
		ElseIf $iV1 < $iV2 Then
			$g_iVictoire = 2
		EndIf
	EndIf
	If $g_iVictoire = 1 Then
		$g_a1[$g_iF_MANCHE] += 1
		__Fight_Ko($g_a2, $g_b2)
		$g_fRingX = _Nova_BodyCenterX($g_b2)
	ElseIf $g_iVictoire = 2 Then
		$g_a2[$g_iF_MANCHE] += 1
		__Fight_Ko($g_a1, $g_b1)
		$g_fRingX = _Nova_BodyCenterX($g_b1)
	EndIf
	$g_iEtat = 3
	$g_iMontre = 170
	$g_iSecousse = 14
	$g_iAnneau = 40
	_Nova_SoundPlay($g_sKo)
	_Nova_SoundPlay($g_sAcclame)
	Return 1
EndFunc   ;==>__Fight_FinManche

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Ko
; Description ...: Puts one fighter on the floor and gives it a small backward push.
; Syntax.........: __Fight_Ko(ByRef $a, ByRef $b)
; Parameters ....: ByRef $a - the fighter table
;                  ByRef $b - the physics body
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: State 5 never leaves, so the rotation in __Fight_Draw keeps
;                  turning until the sprite lies flat: no knock-down animation to author.
; Related .......: __Fight_Draw
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Ko(ByRef $a, ByRef $b)
	$a[$g_iF_ETAT] = 5
	$a[$g_iF_MONTRE] = 0
	$a[$g_iF_ATQ] = 0
	$b[$NOVA_BODY_VX] = ($a[$g_iF_FACE] = 1 ? -260 : 260)
	$b[$NOVA_BODY_VY] = -220
	$b[$NOVA_BODY_GROUND] = 0
	Return 1
EndFunc   ;==>__Fight_Ko

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_ApresManche
; Description ...: Decides what comes after a round: the next one, or the end.
; Syntax.........: __Fight_ApresManche()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The career is written here, once per match, so a quit in the
;                  middle of a round cannot invent a victory.
; Related .......: __Fight_NouvelleManche
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_ApresManche()
	If $g_a1[$g_iF_MANCHE] >= 2 Or $g_a2[$g_iF_MANCHE] >= 2 Then
		$g_iEtat = 4
		$g_iMontre = 60
		If $g_a1[$g_iF_MANCHE] >= 2 Then
			$g_iCarriereG += 1
			_Nova_SoundPlay($g_sAcclame)
		Else
			$g_iCarriereP += 1
		EndIf
		_Nova_SaveSet("victoires", $g_iCarriereG)
		_Nova_SaveSet("defaites", $g_iCarriereP)
		_Nova_SaveWrite(@ScriptDir & "\_arena_save.txt")
		_Nova_MusicStop()
	Else
		$g_iManche += 1
		__Fight_NouvelleManche()
	EndIf
	Return 1
EndFunc   ;==>__Fight_ApresManche

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_NouveauMatch
; Description ...: Resets the score and starts the first round.
; Syntax.........: __Fight_NouveauMatch()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The seed is set per round, not per match, so round two cannot
;                  inherit the random stream of round one and drift.
; Related .......: __Fight_NouvelleManche
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_NouveauMatch()
	Local $i
	For $i = 0 To $g_iF_TAILLE - 1
		$g_a1[$i] = 0
		$g_a2[$i] = 0
	Next
	$g_a1[$g_iF_VIE] = 100
	$g_a2[$g_iF_VIE] = 100
	$g_a1[$g_iF_FACE] = 1
	$g_a2[$g_iF_FACE] = 0
	$g_iManche = 1
	_Nova_MusicStop()
	__Fight_NouvelleManche()
	Return 1
EndFunc   ;==>__Fight_NouveauMatch

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_NouvelleManche
; Description ...: Puts the two fighters back at their mark and starts the intro.
; Syntax.........: __Fight_NouvelleManche()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: Only the round state is reset: the bars, the pips and the hits
;                  landed survive, which is what a round is supposed to do.
; Related .......: __Fight_NouveauMatch
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_NouvelleManche()
	_Nova_Seed(20261105 + $g_iManche)
	$g_b1 = _Nova_BodyCreate(240, $g_iSOL - $g_iBODYH, $g_iBODYW, $g_iBODYH)
	$g_b2 = _Nova_BodyCreate(960 - 240 - $g_iBODYW, $g_iSOL - $g_iBODYH, $g_iBODYW, $g_iBODYH)
	$g_a1[$g_iF_VIE] = 100
	$g_a2[$g_iF_VIE] = 100
	$g_a1[$g_iF_ETAT] = 0
	$g_a2[$g_iF_ETAT] = 0
	$g_a1[$g_iF_MONTRE] = 0
	$g_a2[$g_iF_MONTRE] = 0
	$g_a1[$g_iF_STOP] = 0
	$g_a2[$g_iF_STOP] = 0
	$g_a1[$g_iF_FACE] = 1
	$g_a2[$g_iF_FACE] = 0
	$g_iTemps = $g_iPasRound
	$g_iVictoire = 0
	$g_iSecousse = 0
	$g_iAnneau = 0
	Local $i
	For $i = 0 To UBound($g_aSpark) - 1
		$g_aSpark[$i][0] = 0
	Next
	_Nova_ParticleClear()
	_Nova_Camera(0, 0)
	$g_iEtat = 1
	$g_iMontre = 100
	Return 1
EndFunc   ;==>__Fight_NouvelleManche

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Pan
; Description ...: Stereo position of a sound, from the x that made it.
; Syntax.........: __Fight_Pan($fX)
; Parameters ....: $fX - screen x of the noise
; Return values .: -100 to 100, what _Nova_SoundPan expects.
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: One hit sample for the whole stage: the pan puts it where the
;                  fighters are, so two samples are enough for eight positions.
; Related .......: _Nova_SoundPan
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Pan($fX)
	Return Int(_Nova_Clamp(($fX - _Nova_Width() / 2) * 200 / _Nova_Width(), -100, 100))
EndFunc   ;==>__Fight_Pan

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Camera
; Description ...: Moves the camera by a random notch while a hit is still shaking.
; Syntax.........: __Fight_Camera()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The interface is drawn with RectUI and TextUI, which ignore the
;                  camera, so a shake never pulls the health bars off their frame.
; Related .......: _Nova_Camera
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Camera()
	If $g_iSecousse <= 0 Then
		_Nova_Camera(0, 0)
		Return 0
	EndIf
	Local $fK = $g_iSecousse / 14.0
	_Nova_Camera(_Nova_Random(-6, 6) * $fK, _Nova_Random(-4, 4) * $fK)
	Return 1
EndFunc   ;==>__Fight_Camera

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_SparkAdd
; Description ...: Puts one impact spark in the pool.
; Syntax.........: __Fight_SparkAdd($fX, $fY, $iDuree)
; Parameters ....: $fX - centre x
;                  $fY - centre y
;                  $iDuree - steps the spark lives
; Return values .: 1 when the pool had a free slot.
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The pool is fixed, so a busy exchange cannot grow the game's memory.
; Related .......: __Fight_SparkDraw
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_SparkAdd($fX, $fY, $iDuree)
	Local $i
	For $i = 0 To UBound($g_aSpark) - 1
		If $g_aSpark[$i][0] = 0 Then
			$g_aSpark[$i][0] = 1
			$g_aSpark[$i][1] = $fX
			$g_aSpark[$i][2] = $fY
			$g_aSpark[$i][3] = $iDuree
			$g_aSpark[$i][4] = $iDuree
			$g_aSpark[$i][5] = _Nova_Random(0, 360)
			Return 1
		EndIf
	Next
	Return 0
EndFunc   ;==>__Fight_SparkAdd

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_SparkUpdate
; Description ...: Ages every live spark by one step.
; Syntax.........: __Fight_SparkUpdate($fDT)
; Parameters ....: $fDT - seconds since the last logic step, unused: sparks are stepped
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: 
; Related .......: __Fight_SparkAdd
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_SparkUpdate($fDT)
	Local $i
	For $i = 0 To UBound($g_aSpark) - 1
		If $g_aSpark[$i][0] And $g_aSpark[$i][3] > 0 Then
			$g_aSpark[$i][3] -= 1
			If $g_aSpark[$i][3] <= 0 Then $g_aSpark[$i][0] = 0
		EndIf
	Next
	Return 1
EndFunc   ;==>__Fight_SparkUpdate

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_SparkDraw
; Description ...: Paints the live sparks, growing and turning as they die.
; Syntax.........: __Fight_SparkDraw()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: $fAngle on _Nova_ImageScaled is the engine rotating a bitmap:
;                  one 32x32 sample becomes every impact in the game.
; Related .......: _Nova_ImageScaled
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_SparkDraw()
	Local $i
	For $i = 0 To UBound($g_aSpark) - 1
		If $g_aSpark[$i][0] Then
			Local $f = 1.0 - ($g_aSpark[$i][3] / ($g_aSpark[$i][4] * 1.0))
			Local $iD = Int(28 + $f * 46)
			_Nova_ImageScaled($g_hSpark, $g_aSpark[$i][1] - $iD / 2, $g_aSpark[$i][2] - $iD / 2, $iD, $iD, _
					1.0 - $f * 0.8, 0, 0, $g_aSpark[$i][5] + $f * 120)
		EndIf
	Next
	Return 1
EndFunc   ;==>__Fight_SparkDraw

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Ombre
; Description ...: Paints the shadow of one fighter on the mat.
; Syntax.........: __Fight_Ombre(ByRef $b, ByRef $a)
; Parameters ....: ByRef $b - the physics body
;                  ByRef $a - the fighter table
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The shadow stays on the floor line and fades as the fighter
;                  climbs, which is the cheapest way to sell a jump.
; Related .......: _Nova_Image
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Ombre(ByRef $b, ByRef $a)
	Local $fHaut = $g_iSOL - ($b[$NOVA_BODY_Y] + $b[$NOVA_BODY_H])
	$fHaut = ($fHaut > 0 ? $fHaut : 0)
	Local $fOp = _Nova_Clamp(1.0 - $fHaut / 260.0, 0.15, 1.0)
	_Nova_ImageScaled($g_hShadow, _Nova_BodyCenterX($b) - 34 - $fHaut / 12, $g_iSOL - 8, _
			Int(68 - $fHaut / 6), 16, $fOp)
	Return 1
EndFunc   ;==>__Fight_Ombre

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Pose
; Description ...: Which of the eight frames of the sheet paints this fighter.
; Syntax.........: __Fight_Pose(ByRef $a)
; Parameters ....: ByRef $a - the fighter table
; Return values .: 0 to 7.
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The guard breathes and the walk alternates on step counters, so
;                  no animation table is needed for four frames.
; Related .......: __Fight_Draw
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Pose(ByRef $a)
	Local $iEtat = $a[$g_iF_ETAT]
	If $iEtat = 2 Then Return ($a[$g_iF_ATQ] = 1 ? 4 : 5)
	If $iEtat = 3 Then Return 6
	If $iEtat = 4 Or $iEtat = 5 Then Return 7
	If $iEtat = 1 Then Return (Mod(Int($a[$g_iF_PAS] / 8), 2) ? 2 : 3)
	Return (Mod(Int($a[$g_iF_PAS] / 24), 2) ? 0 : 1)
EndFunc   ;==>__Fight_Pose

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Draw
; Description ...: Paints one fighter: one frame of its sheet, mirrored and turned.
; Syntax.........: __Fight_Draw(ByRef $a, ByRef $b, $hFeuille)
; Parameters ....: ByRef $a - the fighter table
;                  ByRef $b - the physics body
;                  $hFeuille - the 384x64 sheet handle
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The body is 44 wide and the sprite 96, so the drawing is centred
;                  on it. A knocked-out fighter is the same frame rotated to the floor.
; Related .......: _Nova_ImagePart
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Draw(ByRef $a, ByRef $b, $hFeuille)
	Local $fX = _Nova_BodyCenterX($b) - $g_iSPRW / 2
	Local $fY = $b[$NOVA_BODY_Y] + $b[$NOVA_BODY_H] - $g_iSPRH
	Local $fAngle = 0, $fOp = 1.0
	If $a[$g_iF_ETAT] = 5 Then
		Local $iSens = ($a[$g_iF_FACE] = 1 ? -1 : 1)
		$fAngle = $iSens * _Nova_Min(84, $a[$g_iF_MONTRE] * 7)
		$fOp = 0.92
	ElseIf $a[$g_iF_SAUT] Then
		$fAngle = _Nova_Clamp($b[$NOVA_BODY_VY] / 60.0, -7.0, 7.0)
	ElseIf $a[$g_iF_ETAT] = 4 Then
		$fAngle = ($a[$g_iF_FACE] = 1 ? -6 : 6)
	EndIf
	_Nova_ImagePart($hFeuille, __Fight_Pose($a) * 48, 0, 48, 64, $fX, $fY, $g_iSPRW, $g_iSPRH, _
			$fOp, ($a[$g_iF_FACE] <> 1), 0, $fAngle)
	Return 1
EndFunc   ;==>__Fight_Draw

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Couleur
; Description ...: Bar colour for one health value.
; Syntax.........: __Fight_Couleur($iVie)
; Parameters ....: $iVie - 0 to 100
; Return values .: 0xAARRGGBB.
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: 
; Related .......: _Nova_RGB
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Couleur($iVie)
	If $iVie > 55 Then Return _Nova_RGB(96, 208, 112)
	If $iVie > 25 Then Return _Nova_RGB(238, 206, 92)
	Return _Nova_RGB(226, 78, 62)
EndFunc   ;==>__Fight_Couleur

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Hud
; Description ...: Paints the interface: two bars, two names, the pips, the clock.
; Syntax.........: __Fight_Hud()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: Both bars are anchored to the outside edge and empty toward the
;                  centre, which is how a versus bar reads at a glance.
; Related .......: _Nova_RectUI
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Hud()
	Local $iL = 416
	Local $w1 = Int($iL * $g_a1[$g_iF_VIE] / 100)
	Local $w2 = Int($iL * $g_a2[$g_iF_VIE] / 100)
	_Nova_RectUI(20, 20, 424, 34, _Nova_RGBA(8, 10, 18, 205))
	_Nova_RectUI(516, 20, 424, 34, _Nova_RGBA(8, 10, 18, 205))
	_Nova_RectUI(24, 24, $w1, 26, __Fight_Couleur($g_a1[$g_iF_VIE]))
	_Nova_RectUI(936 - $w2, 24, $w2, 26, __Fight_Couleur($g_a2[$g_iF_VIE]))

	_Nova_TextUI("RUBY", 24, 58, _Nova_RGB(246, 118, 96), 15, "Segoe UI", $NOVA_DWRITE_WEIGHT_BOLD)
	_Nova_TextUI("JADE", 936, 58, _Nova_RGB(96, 226, 198), 15, "Segoe UI", $NOVA_DWRITE_WEIGHT_BOLD, _
			$NOVA_DWRITE_TEXTALIGN_TRAILING)

	Local $i
	For $i = 0 To 1
		_Nova_RectUI(24 + $i * 18, 78, 13, 13, ($g_a1[$g_iF_MANCHE] > $i ? _Nova_RGB(238, 206, 92) : _Nova_RGB(48, 52, 62)))
		_Nova_RectUI(923 - $i * 18, 78, 13, 13, ($g_a2[$g_iF_MANCHE] > $i ? _Nova_RGB(238, 206, 92) : _Nova_RGB(48, 52, 62)))
	Next

	_Nova_RectUI(444, 18, 72, 40, _Nova_RGBA(8, 10, 18, 205))
	_Nova_TextUI(StringFormat("%02d", _Nova_Max(0, Int($g_iTemps / 60))), 444, 24, _Nova_RGB(250, 250, 250), 26, _
			"Segoe UI", $NOVA_DWRITE_WEIGHT_BOLD, $NOVA_DWRITE_TEXTALIGN_CENTER, 72)

	; in check mode the corner reads the step count, not the fps: a live number makes
	; the captured png differ from run to run, and the png feeds the image lock
	_Nova_TextUI("Nova " & _Nova_Version() & "  -  " & ($g_Check ? ($g_iPas & " pas") : (Int(_Nova_FPS()) & " IPS")), _
			8, _Nova_Height() - 24, _Nova_RGB(150, 168, 190), 13)
	_Nova_TextUI("A D move   J punch   K kick   L block   SPACE jump   R title   ESC quit", _
			250, _Nova_Height() - 24, _Nova_RGB(126, 142, 166), 13)
	Return 1
EndFunc   ;==>__Fight_Hud

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Banniere
; Description ...: Paints one large centred word over the frame.
; Syntax.........: __Fight_Banniere($sTexte, $iTaille, $iCouleur, $fY)
; Parameters ....: $sTexte - the word
;                  $iTaille - point size
;                  $iCouleur - 0xAARRGGBB
;                  $fY - baseline of the text
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: A dark band behind the word, because the arena has a bright moon
;                  exactly where the text lands.
; Related .......: _Nova_TextUI
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Banniere($sTexte, $iTaille, $iCouleur, $fY)
	_Nova_RectUI(0, $fY - 8, _Nova_Width(), $iTaille + 26, _Nova_RGBA(6, 8, 14, 150))
	_Nova_TextUI($sTexte, 0, $fY, $iCouleur, $iTaille, "Segoe UI", $NOVA_DWRITE_WEIGHT_BOLD, $NOVA_DWRITE_TEXTALIGN_CENTER, _Nova_Width())
	Return 1
EndFunc   ;==>__Fight_Banniere

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Ecran
; Description ...: Paints the four screens that are not the round itself.
; Syntax.........: __Fight_Ecran()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: The title screen is the only place that shows the saved career,
;                  so the captured frame never carries a number that changes between runs.
; Related .......: Draw
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Ecran()
	If $g_iEtat = 0 Then
		_Nova_RectUI(0, 0, _Nova_Width(), _Nova_Height(), _Nova_RGBA(6, 8, 14, 180))
		__Fight_Banniere("NOVA ARENA", 52, _Nova_RGB(246, 240, 208), 132)
		_Nova_TextUI("best of three rounds - one keyboard, one pad, one cpu", 180, 214, _Nova_RGB(220, 230, 240), 18, _
				"Segoe UI", $NOVA_DWRITE_WEIGHT_NORMAL, $NOVA_DWRITE_TEXTALIGN_CENTER, 600)
		_Nova_TextUI("career  " & $g_iCarriereG & " won   " & $g_iCarriereP & " lost", 180, 246, _Nova_RGB(150, 168, 190), 15, _
				"Segoe UI", $NOVA_DWRITE_WEIGHT_NORMAL, $NOVA_DWRITE_TEXTALIGN_CENTER, 600)
		__Fight_Banniere("press ENTER", 24, _Nova_RGB(120, 220, 255), 320)
		_Nova_ImagePart($g_hRuby, 4 * 48, 0, 48, 64, 300, 330, 96, 128)
		_Nova_ImagePart($g_hJade, 5 * 48, 0, 48, 64, 560, 330, 96, 128, 1.0, 1)
	ElseIf $g_iEtat = 1 Then
		If $g_iMontre > 40 Then
			__Fight_Banniere("ROUND " & $g_iManche, 44, _Nova_RGB(250, 250, 250), 200)
		Else
			__Fight_Banniere("FIGHT!", 54, _Nova_RGB(246, 118, 96), 196)
		EndIf
	ElseIf $g_iEtat = 3 Then
		If $g_a1[$g_iF_VIE] <= 0 Or $g_a2[$g_iF_VIE] <= 0 Then
			__Fight_Banniere("K.O.", 64, _Nova_RGB(226, 78, 62), 180)
		Else
			__Fight_Banniere("TIME UP", 44, _Nova_RGB(238, 206, 92), 190)
		EndIf
		If $g_iVictoire = 1 Then
			__Fight_Banniere("RUBY takes the round", 22, _Nova_RGB(250, 250, 250), 268)
		ElseIf $g_iVictoire = 2 Then
			__Fight_Banniere("JADE takes the round", 22, _Nova_RGB(250, 250, 250), 268)
		Else
			__Fight_Banniere("draw", 22, _Nova_RGB(200, 210, 226), 268)
		EndIf
	ElseIf $g_iEtat = 4 Then
		_Nova_RectUI(0, 0, _Nova_Width(), _Nova_Height(), _Nova_RGBA(6, 8, 14, 170))
		If $g_a1[$g_iF_MANCHE] >= 2 Then
			__Fight_Banniere("YOU WIN", 56, _Nova_RGB(96, 208, 112), 180)
		Else
			__Fight_Banniere("DEFEATED", 56, _Nova_RGB(226, 78, 62), 180)
		EndIf
		__Fight_Banniere($g_a1[$g_iF_MANCHE] & " - " & $g_a2[$g_iF_MANCHE] & "   rounds", 24, _Nova_RGB(250, 250, 250), 262)
		__Fight_Banniere("press ENTER", 20, _Nova_RGB(120, 220, 255), 320)
	EndIf
	Return 1
EndFunc   ;==>__Fight_Ecran

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Driver
; Description ...: The hand that plays the game when nobody does, one step at a time.
; Syntax.........: __Fight_Driver()
; Parameters ....: 
; Return values .: 
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: It presses real key states through _Nova_KeyInject, so the game
;                  reads the same input code a human uses - nothing in Update() knows
;                  it is being driven. The rhythm is a modulo on the step counter,
;                  which is why the captured frame is the same frame every run.
; Related .......: _Nova_KeyInject
;                  _Nova_InputScript
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Driver()
	Local $i
	Local $aVk[6] = [$NOVA_VK_LEFT, $NOVA_VK_RIGHT, 0x4A, 0x4B, 0x4C, $NOVA_VK_ENTER]
	For $i = 0 To UBound($aVk) - 1
		_Nova_KeyInject($aVk[$i], 0)
	Next
	If $g_iEtat = 0 Then
		_Nova_KeyInject($NOVA_VK_ENTER, 1)
		Return 1
	EndIf
	If $g_iEtat <> 2 Then Return 1
	Local $fD = _Nova_BodyCenterX($g_b1) - _Nova_BodyCenterX($g_b2)
	Local $fX = $g_b1[$NOVA_BODY_X]
	If Abs($fD) > 76 Then
		; $fD is player minus cpu, so a positive gap means the mark is on the left
		_Nova_KeyInject(($fD > 0 ? $NOVA_VK_LEFT : $NOVA_VK_RIGHT), 1)
	ElseIf $fX < 200 Or $fX > 620 Then
		; a scripted fighter that only ever walks forward grinds into a wall and
		; stays there; walking the pair back to the middle keeps the round readable
		_Nova_KeyInject(($fX < 200 ? $NOVA_VK_RIGHT : $NOVA_VK_LEFT), 1)
	ElseIf Mod($g_iPas, 26) < 3 Then
		_Nova_KeyInject(0x4A, 1) ; direct
	ElseIf Mod($g_iPas, 26) = 9 Then
		_Nova_KeyInject(0x4B, 1) ; sweep
	EndIf
	Return 1
EndFunc   ;==>__Fight_Driver

; -----------------------------------------------------------------------------
; entry point
; -----------------------------------------------------------------------------
$g_Check = ($CmdLine[0] > 0 And ($CmdLine[1] = "/check" Or $CmdLine[1] = "//check")) ? 1 : 0
If $g_Check Then _Nova_SetLog(@ScriptDir & "\_arena_log.txt", 2)

If Not _Nova_Create("Nova Arena", 960, 540, 0) Then
	MsgBox(16, "Nova", "cannot start the engine:" & @LF & _Nova_LastError())
	Exit 2
EndIf

; the six images are drawn by tools/make_art.py, so the folder has no borrowed art
Local $sFaute = __Fight_Manquant()
If $sFaute <> "" Then
	MsgBox(16, "Nova", "missing asset:" & @LF & $sFaute & @LF & @LF & "run:  python tools/make_art.py")
	_Nova_Destroy()
	Exit 3
EndIf

$g_hArena = _Nova_LoadImage(@ScriptDir & "\assets\arena.png")
$g_hRuby = _Nova_LoadImage(@ScriptDir & "\assets\fighter_ruby.png")
$g_hJade = _Nova_LoadImage(@ScriptDir & "\assets\fighter_jade.png")
$g_hSpark = _Nova_LoadImage(@ScriptDir & "\assets\spark.png")
$g_hRing = _Nova_LoadImage(@ScriptDir & "\assets\ring.png")
$g_hShadow = _Nova_LoadImage(@ScriptDir & "\assets\shadow.png")
If $g_hArena = 0 Or $g_hRuby = 0 Or $g_hJade = 0 Or $g_hSpark = 0 Or $g_hRing = 0 Or $g_hShadow = 0 Then
	MsgBox(16, "Nova", "cannot load the images:" & @LF & _Nova_LastError())
	_Nova_Destroy()
	Exit 3
EndIf

; the mat is a tile map: the engine resolves the walls and the floor for us, and
; the sprites are painted by arena.png instead of _Nova_TileDraw, so the sheet the
; map is given is only a handle the engine insists on
Local $sNiv = ""
Local $i
For $i = 0 To 8
	$sNiv &= ($i < 7 ? "#.............#" : "###############") & @LF
Next
$g_iMap = _Nova_TileCreate($sNiv, $g_hShadow, 64, 1)
If $g_iMap = 0 Then
	MsgBox(16, "Nova", "cannot build the floor:" & @LF & _Nova_LastError())
	_Nova_Destroy()
	Exit 4
EndIf
_Nova_TileDefine($g_iMap, "#", 0, 1)

$g_sWhoosh = _Nova_SoundOpen(@ScriptDir & "\assets\whoosh.wav")
$g_sHit = _Nova_SoundOpen(@ScriptDir & "\assets\hit.wav")
$g_sHitForte = _Nova_SoundOpen(@ScriptDir & "\assets\hit_heavy.wav")
$g_sBloc = _Nova_SoundOpen(@ScriptDir & "\assets\block.wav")
$g_sKo = _Nova_SoundOpen(@ScriptDir & "\assets\ko.wav")
$g_sCloche = _Nova_SoundOpen(@ScriptDir & "\assets\bell.wav")
$g_sAcclame = _Nova_SoundOpen(@ScriptDir & "\assets\cheer.wav")
_Nova_PadEnable(1)

If FileExists(@ScriptDir & "\_arena_save.txt") Then
	_Nova_SaveRead(@ScriptDir & "\_arena_save.txt")
	$g_iCarriereG = Int(_Nova_SaveGet("victoires", "0"))
	$g_iCarriereP = Int(_Nova_SaveGet("defaites", "0"))
EndIf
_Nova_MusicPlay(@ScriptDir & "\assets\melody.wav", 1)

__Fight_NouveauMatch()
$g_iEtat = 0 ; the title screen is the first thing a player sees
$g_Limite = ($g_Check ? 420 : 0) ; step the capture is taken at, see Update()
If $g_Check Then _Nova_InputScript(1)

_Nova_Run("Update", "Draw", 60)

Local $iFrames = _Nova_FrameCount()
If $g_Check Then
	; bilan = one line of key=value for the harness
	Local $h = FileOpen(@ScriptDir & "\_arena_out.txt", 2 + 8)
	If $h <> -1 Then
		FileWriteLine($h, "images=" & $iFrames & " pas=" & $g_iPas & " ips=" & Round(_Nova_FPS(), 1) & _
				" vie1=" & $g_a1[$g_iF_VIE] & " vie2=" & $g_a2[$g_iF_VIE] & _
				" frappe1=" & $g_a1[$g_iF_FRAPPE] & " frappe2=" & $g_a2[$g_iF_FRAPPE] & _
				" etat=" & $g_iEtat & " manche=" & $g_iManche & " temps=" & $g_iTemps & _
				" capture=" & $g_CaptureFaite)
		FileClose($h)
	EndIf
	_Nova_Destroy()
	; both fighters must have landed something, otherwise only one of the two
	; attack paths is proven, and the round must still be running at the capture
	Exit ($g_iPas >= $g_Limite And $g_CaptureFaite And $g_a1[$g_iF_FRAPPE] > 0 And _
			$g_a2[$g_iF_FRAPPE] > 0 And $g_a2[$g_iF_VIE] < 100 And $g_iEtat = 2) ? 0 : 1
EndIf

_Nova_MusicStop()
_Nova_ImageFree($g_hArena)
_Nova_ImageFree($g_hRuby)
_Nova_ImageFree($g_hJade)
_Nova_ImageFree($g_hSpark)
_Nova_ImageFree($g_hRing)
_Nova_ImageFree($g_hShadow)
_Nova_SoundClose($g_sWhoosh)
_Nova_SoundClose($g_sHit)
_Nova_SoundClose($g_sHitForte)
_Nova_SoundClose($g_sBloc)
_Nova_SoundClose($g_sKo)
_Nova_SoundClose($g_sCloche)
_Nova_SoundClose($g_sAcclame)
_Nova_Destroy()

; #FUNCTION# ====================================================================================================================
; Name...........: __Fight_Manquant
; Description ...: First asset file that is not on disk, or an empty string.
; Syntax.........: __Fight_Manquant()
; Parameters ....: 
; Return values .: Path of the missing file, "" when the set is complete.
; Author ........: Numeric1
; Modified.......: 
; Remarks .......: Better to say which file is missing than to fail inside
;                  _Nova_LoadImage with a code nobody reads.
; Related .......: _Nova_LoadImage
; Link ..........: 
; Example .......: 
; ===============================================================================================================================
Func __Fight_Manquant()
	Local $aFichiers[14] = ["arena.png", "fighter_ruby.png", "fighter_jade.png", "spark.png", "ring.png", "shadow.png", _
			"whoosh.wav", "hit.wav", "hit_heavy.wav", "block.wav", "ko.wav", "bell.wav", "cheer.wav", "melody.wav"]
	Local $i
	For $i = 0 To UBound($aFichiers) - 1
		If Not FileExists(@ScriptDir & "\assets\" & $aFichiers[$i]) Then Return $aFichiers[$i]
	Next
	Return ""
EndFunc   ;==>__Fight_Manquant
