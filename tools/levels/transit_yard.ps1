# Level data for the Transit Yard, in pixels of the original 1024x1024 background image.
# Used by tools\build_level.ps1 to make scenes\levels\transit_yard.tscn.
# (After that, shapes can also be adjusted by dragging their points in the Godot editor.)

$Level = @{
  Name       = "transit_yard"
  Image      = "res://art/levels/transit_yard/background.png"
  ImagePath  = "art\levels\transit_yard\background.png"
  Scale      = 3.75          # how much the picture is enlarged so people are the right size
  PlayerStart = @(400, 520)  # where the player appears

  # Where you can walk: one outline. Everything outside it is solid.
  Walkable = @(
    # plaza: along the garages and loading dock
    @(62,512), @(330,428), @(515,434), @(610,468), @(760,423), @(850,456), @(765,497),
    @(705,507), @(700,565), @(640,562), @(540,562), @(540,600), @(595,612),
    # down the middle stairs (right side)
    @(700,728),
    # landing, small steps, around the crate, into the tunnel
    @(705,790), @(690,800), @(690,830), @(752,826), @(778,815), @(803,810), @(812,770),
    @(952,748), @(960,855), @(978,862),
    # rail street, along the low front walls
    @(915,888), @(850,900), @(740,957), @(665,995), @(612,1024), @(180,1024), @(160,985),
    # back along the fence side of the rail street
    @(230,962), @(270,950), @(300,900), @(500,842), @(505,890), @(588,885), @(590,805),
    @(592,722),
    # up the middle stairs (left side)
    @(492,600),
    # plaza edge along the pit railings, then the left side
    @(425,608), @(330,630), @(265,642), @(250,665), @(25,707), @(0,712), @(0,600),
    @(105,595), @(105,540), @(62,540)
  )

  # Solid things standing inside the walkable area.
  Obstacles = @(
    ,@(@(151,668), @(162,662), @(173,668), @(162,674))       # lamp post 1 base
    ,@(@(504,583), @(516,577), @(528,583), @(516,589))       # lamp post 2 base
    ,@(@(831,457), @(842,451), @(853,457), @(842,463))       # lamp post 3 base
    ,@(@(553,468), @(572,457), @(593,465), @(593,481), @(574,490), @(553,481))  # crates by the dock
  )

  # Things the player can walk BEHIND: cut out of the picture and drawn over him when
  # he's further back than their base. Base = the y where they touch the ground.
  Occluders = @(
    @{ Name="LampPost1"; Base=673; Points=@(@(151,673),@(151,656),@(156,646),@(156,530),@(160,517),@(170,509),@(183,510),@(192,518),@(196,530),@(196,540),@(211,556),@(211,567),@(183,567),@(183,556),@(188,542),@(188,530),@(183,521),@(172,519),@(166,527),@(166,646),@(172,656),@(173,673)) },
    @{ Name="LampPost2"; Base=587; Points=@(@(504,587),@(504,566),@(510,556),@(510,452),@(506,447),@(498,447),@(494,453),@(494,460),@(506,472),@(507,485),@(476,485),@(477,472),@(486,459),@(486,446),@(492,438),@(503,435),@(515,437),@(521,446),@(521,556),@(527,566),@(528,587)) },
    @{ Name="LampPost3"; Base=461; Points=@(@(831,461),@(831,449),@(836,440),@(836,345),@(830,338),@(822,340),@(818,347),@(818,352),@(830,361),@(831,373),@(800,373),@(801,362),@(810,350),@(811,338),@(818,330),@(830,327),@(842,331),@(847,340),@(847,440),@(851,449),@(852,461)) },
    @{ Name="TunnelLeftPillar"; Base=812; Points=@(@(774,812),@(774,700),@(782,682),@(795,672),@(806,680),@(804,700),@(804,812)) },
    @{ Name="TunnelRightPillar"; Base=860; Points=@(@(957,860),@(958,740),@(948,718),@(935,698),@(948,684),@(962,700),@(974,722),@(979,750),@(979,860)) }
  )

  # Things that are always in front of the player wherever he can stand (railings at the
  # edge of the plaza, the low walls along the front of the rail street).
  Foreground = @(
    @{ Name="PitRailing"; Points=@(@(330,650),@(425,612),@(497,601),@(497,568),@(425,578),@(330,616)) },
    @{ Name="LeftRailing"; Points=@(@(25,711),@(250,669),@(250,638),@(25,680)) },
    @{ Name="StairsRightRailing"; Points=@(@(592,604),@(707,730),@(707,698),@(592,572)) },
    @{ Name="FrontWalls"; Points=@(@(612,1024),@(665,995),@(740,957),@(850,900),@(915,886),@(922,858),@(938,858),@(942,880),@(982,868),@(1024,846),@(1024,1024)) }
  )
}
