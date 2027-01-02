import Foundation

/// Real roads that land vehicles drive.
/// SOURCE: USGS National Transportation Dataset, Michigan, 12 February 2026 (public domain; roads from the US Census Bureau),
/// prd-tnm.s3.amazonaws.com/StagedProducts/Tran/Shape. Fastest way by road class. Where a vehicle starts from is a GUESS.
enum Roads {
    /// To each landing, in the order of `Landing`, on the coast being played.
    static var ambulance: [[Vec]] { switch Coast.now.id { case .ludington: ludington; case .marquette: marquette; case .littlecreek: littlecreek; default: Coast.now.event!.ambulance } }
    private static let ludington = [
        way([(43.96738, -86.42990), (43.96425, -86.42993), (43.96334, -86.42930), (43.95951, -86.42921), (43.95932, -86.42866), (43.95863, -86.42845), (43.95766, -86.42849), (43.95695, -86.42934), (43.95610, -86.42935), (43.95603, -86.43411), (43.95569, -86.43650), (43.95557, -86.45906), (43.95551, -86.45924), (43.95325, -86.45920)]),
        way([(43.69780, -86.36392), (43.69996, -86.36381), (43.70002, -86.36498), (43.70093, -86.36497), (43.70095, -86.36614), (43.70321, -86.36606), (43.70377, -86.39282), (43.72432, -86.39665), (43.72768, -86.39674), (43.72981, -86.39629), (43.73219, -86.39527), (43.74609, -86.38627), (43.74919, -86.38461), (43.75126, -86.38388), (43.75403, -86.38341), (43.75933, -86.38333), (43.76147, -86.38348), (43.76153, -86.38987), (43.76186, -86.39139), (43.76295, -86.39362), (43.76341, -86.39516), (43.76354, -86.39640), (43.76320, -86.39996), (43.76321, -86.40113), (43.76383, -86.40386), (43.76733, -86.41074), (43.76885, -86.41310), (43.77044, -86.41399), (43.77083, -86.41438), (43.77149, -86.41632), (43.77320, -86.41837), (43.77352, -86.41859), (43.77552, -86.41857), (43.77611, -86.41920), (43.77638, -86.43274), (43.78087, -86.43313), (43.78086, -86.43471), (43.78124, -86.43470), (43.78124, -86.43685), (43.78065, -86.43729), (43.78102, -86.43828)]),
        way([(44.26314, -86.29454), (44.26796, -86.29857), (44.26823, -86.29898), (44.26752, -86.30325), (44.26539, -86.31247), (44.26308, -86.31605), (44.26260, -86.31616), (44.26042, -86.31596), (44.25879, -86.31720), (44.25612, -86.31832), (44.25509, -86.31946), (44.25438, -86.31972), (44.25072, -86.31982), (44.25001, -86.32057), (44.24962, -86.32149), (44.24947, -86.32249), (44.24986, -86.33868)]),
    ]
    /// From the hospital on West Baraga Avenue. The harbor road stops where it passes the boat basin.
    private static let marquette = [
        way([(46.53989, -87.40729), (46.53963, -87.40718), (46.53995, -87.40656), (46.53897, -87.40504), (46.53842, -87.40320), (46.53822, -87.39862), (46.53767, -87.39614), (46.53785, -87.39539), (46.53864, -87.39433), (46.54321, -87.39285), (46.54298, -87.39149), (46.54359, -87.39110), (46.54410, -87.39006), (46.54448, -87.38299), (46.54492, -87.38036), (46.54531, -87.38007), (46.54524, -87.37959)], on: .marquette),
        way([(46.53989, -87.40729), (46.53963, -87.40718), (46.54058, -87.40527), (46.54144, -87.40500), (46.54116, -87.40313), (46.54209, -87.40282), (46.54179, -87.40065), (46.54425, -87.39987), (46.54392, -87.39757), (46.54582, -87.39695), (46.55315, -87.39683), (46.55413, -87.39633), (46.57127, -87.39614), (46.57129, -87.39339), (46.57329, -87.39349), (46.57547, -87.39320)], on: .marquette),
        way([(46.53989, -87.40729), (46.54058, -87.40527), (46.54144, -87.40500), (46.54116, -87.40313), (46.54209, -87.40282), (46.54179, -87.40065), (46.54425, -87.39987), (46.54485, -87.40402), (46.54683, -87.40334), (46.55692, -87.40334), (46.55786, -87.40267), (46.56025, -87.40561), (46.56300, -87.40527), (46.56736, -87.40575), (46.56914, -87.40651), (46.56913, -87.40959), (46.56972, -87.41068), (46.57004, -87.41090), (46.57031, -87.40990), (46.57181, -87.40883), (46.57384, -87.42100), (46.57752, -87.42356), (46.57871, -87.42602), (46.58044, -87.42754), (46.58344, -87.43330), (46.58543, -87.44036), (46.58969, -87.44575), (46.59147, -87.44998), (46.59332, -87.45258), (46.59752, -87.45641), (46.60153, -87.45813), (46.60490, -87.46260), (46.60741, -87.46816), (46.61111, -87.47042), (46.61232, -87.47045), (46.61833, -87.46630), (46.62398, -87.46965), (46.62869, -87.46969), (46.63127, -87.47235), (46.63490, -87.47971), (46.63936, -87.49363), (46.64229, -87.50018), (46.65307, -87.51580), (46.66884, -87.53220), (46.67199, -87.53703), (46.67434, -87.54263), (46.67497, -87.54998), (46.67924, -87.56625), (46.68026, -87.56849), (46.68458, -87.57053), (46.69206, -87.57663), (46.70384, -87.59417), (46.70627, -87.59640), (46.71134, -87.59867), (46.72222, -87.61410), (46.73229, -87.62521), (46.75507, -87.65852), (46.76846, -87.68234), (46.77071, -87.68413), (46.78462, -87.69110), (46.78716, -87.69396), (46.79398, -87.70533), (46.79409, -87.71506), (46.79544, -87.72645), (46.79630, -87.72881), (46.79847, -87.73006), (46.80491, -87.72852), (46.81560, -87.72849), (46.81582, -87.73007), (46.82201, -87.73055), (46.82499, -87.72909), (46.82687, -87.72620)], on: .marquette),
    ]
    /// SOURCE: the same dataset, Virginia, 12 February 2026. From the hospital on Independence Boulevard, and from Cheriton for Cape Charles. GUESS for where they start.
    private static let littlecreek = [
        way([(36.86543, -76.13127), (36.86598, -76.13145), (36.86581, -76.13218), (36.87417, -76.13446), (36.87928, -76.13310), (36.88245, -76.13315), (36.89202, -76.13936), (36.89568, -76.14411), (36.90164, -76.14516), (36.90598, -76.14705), (36.90709, -76.15550), (36.90705, -76.16192), (36.90846, -76.16246), (36.91631, -76.16212), (36.91747, -76.16907), (36.91699, -76.17318), (36.91728, -76.17502), (36.91681, -76.17500)], on: .littlecreek),
        way([(36.86543, -76.13127), (36.86598, -76.13145), (36.86581, -76.13218), (36.87417, -76.13446), (36.87928, -76.13310), (36.88226, -76.13308), (36.89138, -76.13888), (36.89298, -76.14029), (36.89419, -76.14205), (36.89449, -76.14180), (36.89696, -76.13882), (36.89897, -76.13763), (36.89990, -76.13288), (36.90097, -76.13074), (36.90217, -76.12960), (36.90388, -76.12887), (36.90717, -76.11193), (36.90810, -76.10034), (36.90773, -76.09404)], on: .littlecreek),
        way([(37.28725, -75.97045), (37.28724, -75.97096), (37.28046, -75.97160), (37.27310, -75.97408), (37.27236, -75.97477), (37.27137, -75.97706), (37.26917, -76.00108), (37.26828, -76.00710), (37.26819, -76.01081), (37.26723, -76.01090), (37.26704, -76.02224)], on: .littlecreek),
    ]
    /// From the hospital along Lakeshore Drive and the state park road, which follow the beach north of the harbor to its end.
    private static let shore = way([(43.96738, -86.42990), (43.96868, -86.43006), (43.96908, -86.43054), (43.96918, -86.43118), (43.97054, -86.43110), (43.97047, -86.43935), (43.96992, -86.45944), (43.98894, -86.45938), (43.99025, -86.45971), (43.99100, -86.46015), (43.99238, -86.46156), (43.99308, -86.46278), (43.99362, -86.46427), (43.99383, -86.46734), (43.99296, -86.47252), (43.99288, -86.47417), (43.99326, -86.47607), (43.99428, -86.47787), (43.99554, -86.47884), (43.99963, -86.48031), (44.00180, -86.48173), (44.01039, -86.48918), (44.01641, -86.49596), (44.01978, -86.49922), (44.02408, -86.50259), (44.02622, -86.50398), (44.02859, -86.50495), (44.03210, -86.50576), (44.03217, -86.50674), (44.03257, -86.50740)])
    /// From the hospital to the wharf where the Dorothy Kane ties up, about four minutes.
    static let wharf = way([(43.96738, -86.42990), (43.96425, -86.42993), (43.96334, -86.42930), (43.95951, -86.42921), (43.95932, -86.42866), (43.95907, -86.42849), (43.95766, -86.42849), (43.95695, -86.42934), (43.95610, -86.42935), (43.95603, -86.43411), (43.95569, -86.43650), (43.95565, -86.43940), (43.94300, -86.43917), (43.94291, -86.44111)])
    /// The whole of it takes about ten minutes.
    static let shoreMinutes = 9.9
    /// The way to the place on it nearest to `p`, and how many minutes that takes.
    static func beach(near p: Vec) -> (road: [Vec], minutes: Double) {
        let all = length(shore), best = (20...200).min { along(shore, Double($0) / 200).distance(to: p) < along(shore, Double($1) / 200).distance(to: p) }!, share = Double(best) / 200
        var road = [shore[0]], gone = 0.0
        for (a, b) in zip(shore, shore.dropFirst()) { gone += a.distance(to: b); if gone >= share * all { break }; road.append(b) }
        return (road + [along(shore, share)], shoreMinutes * share)
    }
    /// To the airfields. Those off the edge of the data that was read are only a place.
    static func airfield(_ f: Airfield) -> [Vec] {
        switch (f, Coast.now.id) {
        case (.mason, .ludington): masonCounty
        case (.manistee, _): blacker
        case (.mason, .marquette): sawyer
        case (.mason, _) where Coast.now.event != nil: Coast.now.event!.toAirport
        default: [f.position]
        }
    }
    private static let masonCounty = way([(43.96738, -86.42990), (43.96868, -86.43006), (43.96908, -86.43054), (43.96918, -86.43118), (43.97054, -86.43110), (43.97064, -86.41914), (43.97428, -86.41914), (43.97424, -86.39988), (43.96452, -86.39995), (43.96339, -86.40183), (43.96337, -86.40807)])
    private static let blacker = way([(44.26314, -86.29454), (44.26823, -86.29898), (44.27264, -86.27170), (44.27468, -86.26191), (44.27520, -86.25996), (44.27599, -86.25807), (44.27863, -86.25350), (44.27565, -86.24891), (44.27541, -86.24809), (44.27527, -86.24611)])
    private static let sawyer = way([(46.53989, -87.40729), (46.53963, -87.40718), (46.53738, -87.41165), (46.53656, -87.41582), (46.53652, -87.41707), (46.53517, -87.41712), (46.53252, -87.41815), (46.53162, -87.41809), (46.52924, -87.41692), (46.52817, -87.41668), (46.52451, -87.41710), (46.52335, -87.41687), (46.51570, -87.41323), (46.51311, -87.41328), (46.51172, -87.41378), (46.51083, -87.41467), (46.51013, -87.41581), (46.50868, -87.42011), (46.50713, -87.42589), (46.50637, -87.42700), (46.50564, -87.42740), (46.50472, -87.42737), (46.50413, -87.42704), (46.50073, -87.42400), (46.49994, -87.42303), (46.49755, -87.41744), (46.49476, -87.41378), (46.49318, -87.41299), (46.48802, -87.41495), (46.47928, -87.41755), (46.47404, -87.42232), (46.46924, -87.42461), (46.46330, -87.42548), (46.45443, -87.42562), (46.45226, -87.42526), (46.44998, -87.42445), (46.42332, -87.41102), (46.41506, -87.40712), (46.41229, -87.40679), (46.39059, -87.40714), (46.37611, -87.40793), (46.35544, -87.40741), (46.35488, -87.40205), (46.35414, -87.40035), (46.35404, -87.39924)], on: .marquette)
    /// The parking places at the launch sites, in the order the cases use.
    static var sites: [Vec] { switch Coast.now.id { case .ludington: ludingtonSites; case .marquette: marquetteSites; case .littlecreek: littlecreekSites; default: Coast.now.event!.siteRoads } }
    private static let littlecreekSites = way([(36.91130, -76.08298), (36.91697, -76.12492), (36.95420, -76.25136)], on: .littlecreek)
    private static let marquetteSites = way([(46.54927, -87.38107), (46.52670, -87.39150), (46.63127, -87.47235)], on: .marquette)
    private static let ludingtonSites = way([(44.03209, -86.50614), (43.95979, -86.46004), (43.93849, -86.45249)])
    // MARK: Officers
    // SOURCE for where they start: the Mason County Sheriff, 302 N. Delia Street (muckrock.com agency page), the Marquette County Sheriff, 236 W. Baraga Avenue
    // (the city's Law Enforcement List, 2014), Virginia Beach's Third Precinct, 926 Independence Boulevard (police.virginiabeach.gov), and Norfolk's Second Precinct,
    // 901 Asbury Avenue, which covers Ocean View (norfolk.gov, Precincts), each placed by the US Census Bureau's geocoder. A car already out on patrol would start
    // somewhere else, so the start is a GUESS. Same road data and speeds as the ambulance.
    /// Past every launch site in turn, always in the same order, so the way the deputy goes gives nothing away.
    static var beaches: [Vec] { switch Coast.now.id { case .ludington: ludingtonBeaches; case .marquette: marquetteBeaches; case .littlecreek: littlecreekBeaches; default: Coast.now.event!.beaches } }
    private static let ludingtonBeaches = way([(43.95790, -86.44365), (43.95563, -86.44362), (43.95569, -86.43650), (43.95603, -86.43411), (43.95627, -86.42135), (43.95613, -86.41509), (43.93278, -86.41719), (43.92656, -86.41753), (43.92615, -86.41853), (43.92508, -86.41944), (43.92429, -86.42045), (43.92261, -86.42158), (43.92206, -86.42221), (43.92153, -86.42344), (43.92081, -86.42596), (43.92058, -86.42968), (43.92094, -86.43205), (43.92114, -86.44440), (43.92651, -86.44461), (43.93051, -86.44591), (43.93211, -86.44754), (43.93299, -86.44987), (43.93338, -86.45001), (43.93461, -86.44927), (43.93520, -86.44922), (43.93681, -86.45081), (43.93779, -86.45221), (43.93849, -86.45249), (43.93779, -86.45221), (43.93681, -86.45081), (43.93520, -86.44922), (43.93461, -86.44927), (43.93338, -86.45001), (43.93299, -86.44987), (43.93211, -86.44754), (43.93051, -86.44591), (43.92651, -86.44461), (43.92114, -86.44440), (43.92094, -86.43205), (43.92058, -86.42947), (43.92081, -86.42596), (43.92189, -86.42251), (43.92261, -86.42158), (43.92429, -86.42045), (43.92508, -86.41944), (43.92615, -86.41853), (43.92656, -86.41753), (43.93278, -86.41719), (43.95613, -86.41509), (43.95629, -86.42019), (43.95603, -86.43411), (43.95569, -86.43650), (43.95551, -86.45924), (43.95654, -86.45925), (43.95662, -86.45998), (43.95690, -86.46012), (43.95979, -86.46004), (43.96132, -86.46008), (43.96146, -86.45932), (43.98859, -86.45937), (43.99065, -86.45992), (43.99238, -86.46156), (43.99308, -86.46278), (43.99362, -86.46427), (43.99383, -86.46734), (43.99296, -86.47252), (43.99288, -86.47417), (43.99326, -86.47607), (43.99428, -86.47787), (43.99554, -86.47884), (43.99963, -86.48031), (44.00211, -86.48197), (44.01039, -86.48918), (44.01553, -86.49501), (44.01880, -86.49832), (44.02408, -86.50259), (44.02666, -86.50420), (44.02859, -86.50495), (44.03210, -86.50576), (44.03209, -86.50614)])
    private static let marquetteBeaches = way([(46.54136, -87.39780), (46.54075, -87.39359), (46.53903, -87.39415), (46.53721, -87.39536), (46.53460, -87.39633), (46.53160, -87.39656), (46.53154, -87.39454), (46.53090, -87.39358), (46.52670, -87.39150), (46.53090, -87.39358), (46.53154, -87.39454), (46.53160, -87.39656), (46.53460, -87.39633), (46.53721, -87.39536), (46.53903, -87.39415), (46.54419, -87.39255), (46.54410, -87.39178), (46.54448, -87.39121), (46.54522, -87.39051), (46.54617, -87.39046), (46.54616, -87.38920), (46.54720, -87.38917), (46.54723, -87.38625), (46.54924, -87.38623), (46.54927, -87.38107), (46.55329, -87.38400), (46.55386, -87.38402), (46.55534, -87.38349), (46.55610, -87.38363), (46.55771, -87.38556), (46.56059, -87.38817), (46.56142, -87.38930), (46.56291, -87.39009), (46.56413, -87.39105), (46.56398, -87.39210), (46.56402, -87.40571), (46.56736, -87.40575), (46.56914, -87.40651), (46.56913, -87.40959), (46.56940, -87.41027), (46.57004, -87.41090), (46.57031, -87.40990), (46.57181, -87.40883), (46.57249, -87.41236), (46.57355, -87.41995), (46.57384, -87.42100), (46.57422, -87.42154), (46.57634, -87.42261), (46.57752, -87.42356), (46.57804, -87.42432), (46.57871, -87.42602), (46.58044, -87.42754), (46.58157, -87.42999), (46.58344, -87.43330), (46.58434, -87.43724), (46.58543, -87.44036), (46.58736, -87.44237), (46.58969, -87.44575), (46.59121, -87.44949), (46.59305, -87.45228), (46.59623, -87.45485), (46.59752, -87.45641), (46.60153, -87.45813), (46.60318, -87.46067), (46.60490, -87.46260), (46.60717, -87.46790), (46.61049, -87.47010), (46.61135, -87.47048), (46.61274, -87.47032), (46.61734, -87.46663), (46.61833, -87.46630), (46.62398, -87.46965), (46.62869, -87.46969), (46.62946, -87.47029), (46.63127, -87.47235)], on: .marquette)
    private static let littlecreekBeaches = way([(36.86949, -76.13340), (36.87464, -76.13469), (36.87918, -76.13335), (36.88224, -76.13331), (36.89179, -76.13944), (36.89307, -76.14072), (36.89404, -76.14218), (36.89696, -76.13882), (36.89770, -76.13814), (36.89897, -76.13763), (36.89990, -76.13288), (36.90045, -76.13154), (36.90109, -76.13060), (36.90217, -76.12960), (36.90388, -76.12887), (36.90695, -76.11347), (36.90810, -76.10034), (36.90739, -76.08872), (36.90752, -76.08661), (36.90811, -76.08487), (36.90929, -76.08293), (36.91014, -76.08357), (36.91048, -76.08275), (36.91079, -76.08269), (36.91130, -76.08298), (36.91079, -76.08269), (36.91048, -76.08275), (36.91014, -76.08357), (36.90929, -76.08293), (36.90811, -76.08487), (36.90746, -76.08695), (36.90739, -76.08872), (36.90810, -76.10034), (36.90712, -76.11237), (36.90776, -76.11270), (36.90878, -76.11488), (36.90956, -76.11588), (36.91084, -76.11507), (36.91154, -76.11546), (36.91207, -76.11538), (36.91267, -76.11715), (36.91349, -76.11859), (36.91389, -76.11989), (36.91421, -76.12205), (36.91511, -76.12166), (36.91654, -76.12512), (36.91697, -76.12492), (36.91510, -76.12565), (36.91616, -76.12992), (36.91672, -76.13041), (36.91576, -76.13073), (36.91430, -76.13108), (36.91222, -76.13113), (36.91020, -76.13064), (36.90537, -76.12892), (36.90388, -76.12887), (36.90385, -76.13123), (36.90712, -76.15609), (36.90698, -76.16495), (36.90733, -76.16998), (36.90711, -76.17154), (36.90568, -76.17718), (36.90568, -76.17875), (36.90602, -76.18032), (36.90700, -76.18277), (36.90744, -76.18346), (36.90969, -76.18576), (36.91203, -76.18920), (36.91329, -76.19023), (36.91803, -76.19253), (36.91898, -76.19272), (36.92414, -76.19188), (36.92762, -76.19097), (36.92900, -76.19137), (36.92999, -76.19230), (36.93070, -76.19393), (36.93166, -76.19971), (36.93580, -76.21560), (36.93651, -76.21720), (36.94039, -76.22846), (36.94266, -76.23304), (36.94579, -76.23838), (36.94921, -76.24326), (36.94993, -76.24588), (36.95041, -76.24683), (36.95241, -76.24964), (36.95420, -76.25136)], on: .littlecreek)
    /// To the shore end of the breakwater, where the deputies leave the car, and then out along it on foot to the light.
    /// SOURCE: officers and deputies walked out on Ludington's north pier in life jackets to reach two men (Michigan DNR, content.govdelivery.com/accounts/MIDNR/bulletins/2af2cab).
    static var toBreakwater: (road: [Vec], foot: [Vec]) {
        if let w = Coast.now.event?.toBreakwater { return w }
        let home = Coast.now.id == .ludington, road = home ? ludingtonPier : marquettePier, wall = home ? Array(Place.breakwaters[0].reversed()) : Place.marquetteWalls.lines[0]
        return (road, [road.last!] + wall)
    }
    private static let ludingtonPier = way([(43.95790, -86.44365), (43.95563, -86.44362), (43.95548, -86.46115)])
    private static let marquettePier = way([(46.54136, -87.39780), (46.54075, -87.39359), (46.54321, -87.39285), (46.54298, -87.39149), (46.54359, -87.39110), (46.54410, -87.39006), (46.54448, -87.38299), (46.54492, -87.38036), (46.54531, -87.38007), (46.54532, -87.37901), (46.54624, -87.37873)], on: .marquette)
    /// To the beach beside it: the north side at Ludington, McCarty's Cove at Marquette.
    static var besideBreakwater: [Vec] { Coast.now.event?.besideBreakwater ?? (Coast.now.id == .ludington ? ludingtonBeach : marquetteBeach) }
    private static let ludingtonBeach = way([(43.95790, -86.44365), (43.95563, -86.44362), (43.95551, -86.45924), (43.95654, -86.45925), (43.95662, -86.45998), (43.95690, -86.46012), (43.95760, -86.46011)])
    private static let marquetteBeach = way([(46.54136, -87.39780), (46.54075, -87.39359), (46.54419, -87.39255), (46.54410, -87.39178), (46.54448, -87.39121), (46.54522, -87.39051), (46.54617, -87.39046), (46.54616, -87.38920), (46.54720, -87.38917), (46.54723, -87.38625), (46.54924, -87.38623), (46.54927, -87.38107)], on: .marquette)
    /// To the state park, and then on foot to Big Sable Light. The walk is drawn roughly, because the data has no path there. GUESS.
    static let bigSable = (road: way([(43.95790, -86.44365), (43.95563, -86.44362), (43.95551, -86.45924), (43.97437, -86.45949), (43.98859, -86.45937), (43.99052, -86.45984), (43.99144, -86.46050), (43.99238, -86.46156), (43.99308, -86.46278), (43.99362, -86.46427), (43.99383, -86.46734), (43.99296, -86.47252), (43.99288, -86.47417), (43.99326, -86.47607), (43.99428, -86.47787), (43.99554, -86.47884), (43.99963, -86.48031), (44.00211, -86.48197), (44.01039, -86.48918), (44.01553, -86.49501), (44.01880, -86.49832), (44.02492, -86.50319), (44.02802, -86.50477), (44.03210, -86.50576), (44.03250, -86.50469), (44.03324, -86.50350), (44.03486, -86.50236), (44.03549, -86.50132), (44.03622, -86.50234), (44.03670, -86.50203), (44.03684, -86.50232), (44.03853, -86.50233)]), foot: way([(44.03853, -86.50233), (44.04500, -86.50600), (44.05200, -86.51000), (44.05770, -86.51440)]))
    /// To the city's ramp at the foot of Loomis Street. SOURCE: ludington.mi.us, Boat Ramps.
    static let boatRamp = way([(43.95790, -86.44365), (43.95563, -86.44362), (43.95557, -86.45906), (43.95551, -86.45924), (43.95420, -86.45921)])
    /// To the ramp at Lynnhaven Inlet, and to the beach at Ocean View for the police and for the ambulance.
    static let lynnhavenRamp = way([(36.86949, -76.13340), (36.87464, -76.13469), (36.87918, -76.13335), (36.88224, -76.13331), (36.89179, -76.13944), (36.89307, -76.14072), (36.89404, -76.14218), (36.89696, -76.13882), (36.89770, -76.13814), (36.89897, -76.13763), (36.89990, -76.13288), (36.90045, -76.13154), (36.90109, -76.13060), (36.90217, -76.12960), (36.90388, -76.12887), (36.90717, -76.11193), (36.90810, -76.10034), (36.90773, -76.09404)], on: .littlecreek)
    static let oceanView = way([(36.91182, -76.25128), (36.91146, -76.25177), (36.91131, -76.25240), (36.91223, -76.25529), (36.91611, -76.25397), (36.92352, -76.25246), (36.92512, -76.25243), (36.93922, -76.25466), (36.94129, -76.25559), (36.94416, -76.25797), (36.94673, -76.25828), (36.95236, -76.25199), (36.95254, -76.25151), (36.95363, -76.25182), (36.95420, -76.25136)], on: .littlecreek)
    static let oceanViewAmbulance = way([(36.86543, -76.13127), (36.86598, -76.13145), (36.86581, -76.13218), (36.87417, -76.13446), (36.87541, -76.13434), (36.87928, -76.13310), (36.88180, -76.13298), (36.88245, -76.13315), (36.88415, -76.13442), (36.89202, -76.13936), (36.89343, -76.14086), (36.89487, -76.14335), (36.89568, -76.14411), (36.89635, -76.14438), (36.89974, -76.14473), (36.90164, -76.14516), (36.90586, -76.14702), (36.90697, -76.15547), (36.90683, -76.16442), (36.90718, -76.16993), (36.90698, -76.17142), (36.90561, -76.17685), (36.90555, -76.17878), (36.90585, -76.18016), (36.90690, -76.18278), (36.90758, -76.18384), (36.90971, -76.18593), (36.91245, -76.18981), (36.91844, -76.19286), (36.91956, -76.19291), (36.92778, -76.19112), (36.92906, -76.19154), (36.93004, -76.19255), (36.93055, -76.19372), (36.93166, -76.19971), (36.93580, -76.21560), (36.93651, -76.21720), (36.94039, -76.22846), (36.94266, -76.23304), (36.94579, -76.23838), (36.94921, -76.24326), (36.94993, -76.24588), (36.95041, -76.24683), (36.95241, -76.24964), (36.95420, -76.25136)], on: .littlecreek)
    static func way(_ p: [(Double, Double)], on coast: Coast.ID = .ludington) -> [Vec] { let c = Coast.byID(coast).chart; return p.map { c.position(latitude: $0.0, longitude: $0.1) } }
    static func length(_ p: [Vec]) -> Double { zip(p, p.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } }
    /// The place a share of the way along.
    static func along(_ p: [Vec], _ share: Double) -> Vec {
        var left = length(p) * min(max(share, 0), 1)
        for (a, b) in zip(p, p.dropFirst()) { let d = a.distance(to: b); if left <= d, d > 0 { return a + (b - a) * (left / d) }; left -= d }
        return p.last!
    }
}

/// Something on land the station has been told about. It is drawn where it should be by now, not where it is.
public struct LandVehicle: Equatable, Sendable {
    public enum Kind: Sendable { case ambulance, officers, ranger, medevac }
    public let kind: Kind, position: Vec, road: [Vec], title: String, second: String
    /// The part of the way they go on foot, if any, after the road.
    public var foot: [Vec] = []
    /// The letter in the box: A for an ambulance, H for the medical helicopter, D for a deputy, P for the police of a city or of the bridge, R for a park ranger.
    public var letter: String { kind == .ambulance ? "A" : kind == .medevac ? "H" : kind == .ranger ? "R" : Coast.now.id == .littlecreek || Coast.now.event != nil ? "P" : "D" }
}

extension Game {
    /// From County's calls only.
    public var landVehicles: [LandVehicle] {
        guard !isClosed else { return [] }
        var all: [LandVehicle] = []
        /// One on its way, or there. The last stretch before the due time is the drive.
        func add(_ road: [Vec], _ due: Double, _ minutes: Double, there: Bool? = nil, two: Bool = false, _ place: String) {
            let isThere = there ?? (state.clock >= due), who = two ? "2 AMBULANCES" : "AMBULANCE"
            all.append(LandVehicle(kind: .ambulance, position: isThere ? road.last! : Roads.along(road, 1 - (due - state.clock) / (minutes * 60)), road: road, title: isThere ? "\(who) WAITING" : "\(who) DUE \(Clock.text(due))", second: place))
        }
        func heard(_ lines: String..., since: Double = 0) -> Bool { state.messages.contains { $0.time >= since && lines.contains($0.line) } }
        let s = state.flight, home = Landing.ludington
        if wreck?.ending != nil || state.handover?.given != nil {
            // The medics have everyone, and the ambulance has left. A burned boat can keep the case open long after that.
        } else if let a = ambulance {
            if heard("medicYes", "medicThere", "staged") { add(Roads.ambulance[a.landing.rawValue], a.due, a.landing.driveMinutes, there: a.isThere, a.landing.name) }
        } else if state.kind == .ice {
            // County sends two to the beach, as near as the road goes to where the ice was first reported.
            if let at = s?.staged, heard("staged"), let p = s?.known.first?.position { let b = Roads.beach(near: p); add(b.road, at + (5.5 + b.minutes) * 60, b.minutes, two: true, "At the beach") }
        } else if let due = s?.early {
            if heard("medicYes", "staged") || s!.used.contains("noAmbulance") { let atWharf = state.kind == .tug; add(atWharf ? Roads.wharf : Roads.ambulance[0], due, home.driveMinutes, atWharf ? "At the wharf" : home.name) }
        } else if let q = state.queue.first(where: { $0.tag == "docked" }), heard("medicYes") {
            // 29500 is at the dock with the first ones found, waiting for it.
            add(Roads.ambulance[0], q.time - 120, home.driveMinutes, home.name)
        }
        if let l = s?.lift, let f = l.goal, let due = l.medic, heard("liftCountyYes", "liftSectorYes", "liftWaits", "farSectorYes", "farWaits", since: due - (f.ambulanceMinutes + 0.6) * 60) { add(Roads.airfield(f), due, f.driveMinutes, f.name) }
        if isBay, state.handover == nil {
            // Dispatch sends these itself, and nobody calls again to say they are there.
            if let at = said("lcxMedic") { add(Roads.ambulance[0], at + home.ambulanceMinutes * 60, home.driveMinutes, home.name) }
            if let at = said("lcqBeach") { add(Roads.oceanViewAmbulance, at + (5 + Tuning.oceanViewMinutes) * 60, Tuning.oceanViewMinutes, "At the beach") }
        }
        return all + [medevacShown].compactMap { $0 } + officers
    }
    /// When a line was last said.
    private func said(_ lines: String...) -> Double? { state.messages.last { lines.contains($0.line) }?.time }
    /// Deputies and police, from what County, Dispatch and the bridge police have said. Where they are on the way is where they should be by now.
    /// Until somebody calls to say they are there, they are never shown as there.
    private var officers: [LandVehicle] {
        var all: [LandVehicle] = []
        let t = state.clock, one = Script.shown("DEPUTY"), two = "2 DEPUTIES"
        func post(_ p: Vec, _ who: String, _ doing: String) { all.append(LandVehicle(kind: .officers, position: p, road: [], title: who, second: doing)) }
        /// By road, and then on foot for the rest of the time.
        func send(_ road: [Vec], foot: [Vec] = [], from start: Double, to due: Double, driving: Double = 1, there: Bool, _ who: String, _ doing: String, walking: String = "", _ done: String) {
            // Once somebody is aboard the boat, those who aren't there yet turn back.
            guard there || state.handover == nil else { return }
            let share = min(max((t - start) / max(due - start, 1), 0), 1), walks = !foot.isEmpty && share >= driving
            let p = there ? (foot.last ?? road.last!) : walks ? Roads.along(foot, driving < 1 ? (share - driving) / (1 - driving) : 1) : Roads.along(road, share / driving)
            all.append(LandVehicle(kind: .officers, position: p, road: road, title: who, second: there ? done : walks ? walking : doing, foot: foot))
        }
        func due(_ tag: String, _ otherwise: Double) -> Double { state.queue.first { $0.tag == tag }?.time ?? otherwise }
        // Nobody tells the station where the car is until County calls back. Until then the deputy goes past every beach in the usual order.
        if said("family", "safe", "wasHome") == nil {
            if let site = launchSite { post(Roads.sites[site], one, "Found the car here") }
            else if let at = said("countyRoger"), said("noCar", "car") == nil, state.handover == nil { send(Roads.beaches, from: at, to: at + Tuning.beachesMinutes * 60, there: false, one, "Checking the beaches", "") }
        }
        // Out along the breakwater, or to the beach beside it.
        if let at = said("bwDeputiesRoger"), let place = state.story?.deputiesAt {
            let there = said("bwDeputiesLake", "bwDeputiesHarbor", "bwDeputiesNothing") != nil, end = state.story?.deputiesDue ?? at + 9 * 60
            if place == "pier" { let w = Roads.toBreakwater; send(w.road, foot: w.foot, from: at, to: end, driving: 0.3, there: there, two, "On the way", walking: "Walking out", "At the light") }
            else { send(Roads.besideBreakwater, from: at, to: end, there: there, two, "On the way", "On the beach") }
        }
        // County says these two are starting out along it, so they have parked already.
        if let at = said("prDeputiesRoger") {
            send([], foot: Roads.toBreakwater.foot, from: at, to: state.story?.deputiesDue ?? at + 9 * 60, driving: 0, there: said("prHeardNone", "prHeardMany", "prHeardOne") != nil, two, "", walking: "Walking out", "Listening at the light")
        }
        // A ranger with binoculars. Nobody says where they climb, so they are drawn at the state park's beach. GUESS.
        if said("rgRoger") != nil { all.append(LandVehicle(kind: .ranger, position: Roads.sites[0], road: [], title: "PARK RANGER", second: said("rgSees", "rgNothing") == nil ? "Going up to look" : "Looking from up high")) }
        // The mayday with nobody there.
        if let at = said("hxCountyWait"), said("hxCountyTrailer", "hxCountyNone") == nil {
            // By road it is under two minutes. GUESS: two.
            if t < at + 120 { send(Roads.boatRamp, from: at, to: at + 120, there: false, one, "On the way to the boat ramp", "") } else { post(Roads.boatRamp.last!, one, "Checking the boat ramp") }
        }
        if let at = said("hxDeputiesRoger") {
            send(Roads.bigSable.road, foot: Roads.bigSable.foot, from: at, to: due("hxLight", at), driving: 0.35, there: said("hxLightLocked", "hxRadio") != nil, one, "On the way", walking: "Walking to the lighthouse", "At the lighthouse")
        }
        guard isBay || said("skBridgeSeen") != nil else { return all }
        if let at = said("lcvRampWait") { send(Roads.lynnhavenRamp, from: at, to: due("lcvRamp", at), there: said("lcvRamp") != nil, "OFFICER", "On the way to the ramp", "With his car") }
        if let at = said("lcqBeach") { let end = at + 7 * 60; send(Roads.oceanView, from: at, to: end, there: t >= end, "OFFICERS", "On the way to the beach", "On the beach") }
        // The bridge police are on the bridge-tunnel already. They are shown once they have said where they stand.
        if said("lcrReport") != nil { post(Story.secondIsland, "BRIDGE POLICE", "Watching the rocks") }
        if said("lctWhere") != nil { post(onBridge(state.truth.separation), "BRIDGE POLICE", "At the broken rail") }
        if let at = said("skBridgeSeen"), let p = state.story?.known.last(where: { $0.time <= at })?.position { post(onBridge(p), "BRIDGE POLICE", "Above the boat") }
        return all
    }
    /// The place on the bridge nearest to `p`.
    private func onBridge(_ p: Vec) -> Vec {
        var best = p, least = Double.infinity
        for line in Coast.now.trestles { for (a, b) in zip(line, line.dropFirst()) {
            let d = b - a, k = min(max(((p.x - a.x) * d.x + (p.y - a.y) * d.y) / (d.x * d.x + d.y * d.y), 0), 1), q = a + d * k
            if q.distance(to: p) < least { least = q.distance(to: p); best = q }
        } }
        return best
    }
    /// The launch site County named, once it has.
    private var launchSite: Int? { state.evidence.lazy.compactMap { e -> Int? in if case .launched(let at, _) = e { return Truth.sites.firstIndex(of: at) }; return nil }.last }
}
