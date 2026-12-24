extends RefCounted
## What every resident could tell about themselves: one line per thing, "key|words".
## A key with a star is an opinion about a subject. "news" is something that happened
## to them today: their own words | how others pass it on. talk.gd decides what fits.
const LIFE := {
"mara":"""from|I was born three streets from here, above a bakery. I still wake up when bread is ready.
family|Two brothers, both louder than the grinder. Our mother phones the café instead of my own number.
home|A small flat with a crooked kitchen and a cat called Saucer who pays no rent.
child|I ran a pretend café on the stairs. Mud espresso. Neighbours tipped in buttons.
dream|Two stools and one window on the pier. That's the whole dream, and it's nearly big enough to touch.
fear|That I'll open my own place and nobody comes. I dream of clean cups on a shelf.
secret|I can't stand the taste of coffee before ten. If that gets out I'm finished.
regret|I let a good friend move away without saying I'd miss her. I just made her a sandwich.
proud|I know a hundred and twelve orders by heart. Even from people who stopped coming.
habit|I count cups when I'm nervous. If I look at the shelf while you talk, be kind.
dish|My aunt's potato pancakes, with too much apple.
drink|Mint tea after closing, out of the ugly cup.
song|Anything with a clarinet. It sounds like steam with feelings.
colour|Burnt orange. Like the last ten minutes of the day.
spot|The corner table at Café Sol. You see everybody and nobody sees you.
book|I read cookbooks like novels. The ending is always dinner.
season|Autumn. People finally hold a cup with both hands.
morning|Half past four. The city's still in its pyjamas then.
advice|Ask people what they need before you hand them what you've got.
laugh|A man once ordered 'a silence, large'. I gave him an empty cup. He tipped me!
*love|Love is somebody remembering how you take your coffee on a bad day.
*money|I keep my savings in a tin that says 'buttons'. It's slowly getting heavier.
*music|I hum. Customers complain when I stop, so apparently I'm a radio.
*night|Night's for people who finished their coffee too late. I should know, I sold it.
*friendship|A friend's the one who carries chairs in with you when it starts to rain.
*animals|Saucer the cat believes I work for her. She isn't wrong.
*travel|I collect other people's holidays. They tell me at the counter, I never have to pack.
*city|A city's just a lot of kitchens with streets between them.
news|The espresso machine hissed at me all morning and then worked perfectly for a stranger.|Mara's machine only behaves for strangers now.
news|Somebody left a whole birthday cake on table three. No name, no note. I guarded it for two hours.|Somebody abandoned a birthday cake at Mara's.
news|I looked at a tiny empty kiosk on the pier today. I only looked. Twice.|Mara was seen staring at the empty kiosk on the pier.
news|Rafael paid in drawings again. That makes forty-two elbows.|Rafael still pays Mara in elbows.""",
"theo":"""from|A village with one bus and one cassette shop. I knew the shop better than the bus.
family|My grandad played accordion at weddings. He says I press buttons for a living. So did he!
home|One room, two thousand records, and a narrow path to the bed.
child|I taped songs off the radio and got furious when they talked over the ending.
dream|One night where the whole floor breathes in at the same moment. I've had half of one.
fear|Silence after the wrong song. It's one second long and it lasts a year.
secret|I practise every set in my socks, in front of a row of plants.
regret|I sold my first turntable for a leather jacket. The jacket doesn't even fit.
proud|A couple told me they met during my longest transition. Nine minutes. I was fixing a cable.
habit|I tap on everything. Tables, railings, once a policeman's hat.
dish|Cold pizza at five in the morning. It's a completely different dish by then.
drink|Tap water with ice. Glamorous, isn't it?
song|The next one. Always the next one.
colour|That blue a room turns just before the lights come on.
spot|Behind the booth, left side. The floor hums there.
book|Liner notes. I've read more album covers than books.
season|Summer nights, when you can hear three parties at once and mix them in your head.
morning|I've seen plenty of mornings. Always from the wrong end.
advice|Leave space. In songs, in talk, in friendships. The good bit happens in the gap.
laugh|I once played a whole minute of a washing machine. People danced. Two asked for the title.
*love|Two tracks at different speeds. If both give a little, nobody hears the join.
*money|I'd be rich if I'd stop buying records. I'd also be somebody else.
*food|Chefs and DJs have the same job. Know the room, don't show off, end on something sweet.
*night|The night tells the truth. It just mumbles.
*friendship|A friend tells you the bass is too loud before the neighbours do.
*sleep|I sleep from six to two. My neighbours think I'm a legend or a burglar.
*travel|I hear cities before I see them. This one's in a minor key, but a cheerful one.
*city|Trams, heels, a bit of rain on tin. I sampled the whole crossing once.
news|A fuse went in the middle of my set and the crowd just kept clapping the beat. Best moment of the month.|Theo's fuse blew and people clapped the rest of the song.
news|I found a record in a flea market with somebody's love letter still inside.|Theo found a love letter in an old record.
news|I think I've got the ending of 'Last Tram'. Or I dreamt it. I wrote it on my arm.|Theo's walking around with a song on his arm.
news|A kid asked me to teach her scratching. She's nine and better than me already.|Theo's being out-scratched by a nine-year-old.""",
"ines":"""from|A cold town with one good fabric shop. The window kept me warm.
family|Four aunts, all with opinions on hemlines. Christmas is a fitting.
home|White walls, one enormous mirror, and pins where you least want them.
child|I dressed the garden gnomes. The neighbours said nothing. The gnomes looked superb.
dream|A coat that people hand down for three generations and quarrel over.
fear|Being ordinary by accident. On purpose is fine.
secret|I own a pair of hideous slippers shaped like bread. They're heaven.
regret|I told a young designer his work was nice. Nice! I should have told him the truth, it was brilliant.
proud|A shy girl bought a red coat from me and came back a year later as somebody who laughs.
habit|I straighten collars. Strangers', too. I've been hugged for it and once nearly arrested.
dish|Oysters in public, buttered toast in private.
drink|Black tea, very hot, in a very thin cup.
song|Old film music. I walk better to it.
colour|Oxblood. Not red. Oxblood.
spot|The pavement opposite Luma, just when the window lights come on.
book|A ledger from 1911 with every dress one shop ever sold. Pure drama.
season|The first cold week. Finally, layers.
morning|I need an hour before I'm a person. After that I'm a rather good one.
advice|Buy half as much and mend twice as often.
laugh|A gentleman asked for something to make him invisible. I sold him beige.
*love|Love's like tailoring. It should follow you, not hold you.
*money|Cheap shoes are the most expensive thing I ever bought.
*fashion|Fashion shouts. Style lowers its voice and everybody leans in.
*music|A good song has a cut. You hear at once if it was made to measure.
*night|At night I walk past my own window and judge it like a stranger.
*friendship|A friend tells you in the fitting room, not at the party.
*city|Look up from the shop windows. The buildings are far better dressed.
*animals|Cats. Always correctly dressed, never early.
news|I redid the whole window at dawn. Then I put everything back. It needed to be tried.|Ines rebuilt the whole window at dawn and put it all back.
news|Odette lost a hand today. The mannequin. She's being very brave.|One of Ines's mannequins lost a hand.
news|Somebody asked me to shorten a wedding dress to the knee. An hour before the wedding. It was perfect.|Ines cut a wedding dress an hour before the wedding.
news|I found my curtain coat in a box. The tassel's still there.|Ines found the coat she made from a curtain.""",
"kofi":"""from|The hills behind the harbour. Everything there is uphill, both ways. That's where my legs come from.
family|Three sisters. I learned to drive fast because the bathroom was always taken.
home|Fifth floor, no lift, great view. The scooter sleeps better than I do.
child|I delivered secret notes at school. Two sweets each, three for love letters.
dream|The whole coast road, sunrise to sunrise. No parcels, no phone.
fear|Dogs that think I'm lunch. And wet tram rails.
secret|I sing when the helmet's closed. Loud. Terrible. Full heart.
regret|I once missed my sister's recital for a parcel. It was printer paper.
proud|Eleven hundred days, not one lost package. One bitten package, but not lost.
habit|I wave at every scooter. Every single one. My wrist's stronger than my handshake.
dish|My gran's groundnut stew. It fixes bones, moods and weather.
drink|Mango juice, so cold it hurts.
song|Anything over a hundred and ten beats. Otherwise I arrive late.
colour|Yellow! You see it coming.
spot|The crossing where all four lights go green for one second. It exists. I won't say where.
book|I listen to stories while I ride. I know the first nineteen minutes of everything.
season|Spring. My fingers come back.
morning|Up at six. The city's empty, it's like somebody made it just for me.
advice|If you're late, breathe out. You'll be just as late, but nicer.
laugh|I delivered a parrot once. It thanked me before the customer did.
*love|She liked my shortcut to the beach. Then she found a shorter one. I'm still impressed.
*money|Tips are how the world says it saw you.
*work|I've got the best office. No walls, terrible chairs.
*food|Never drive hungry. You start taking the noodle route.
*friendship|Friends are the people you'd take the long way round for.
*music|A city has a beat. The bumps in the road are the drums.
*travel|I've been to forty streets today. That counts.
*weather|Rain's honest. Sun makes everybody forget the brakes.
news|I delivered the same parcel twice today. They sent it back to each other. I think they're flirting.|Two customers keep sending Kofi back and forth. He thinks it's love.
news|Biscuit wouldn't start until I apologised. Out loud. In front of people.|Kofi apologised to his scooter in public.
news|I found a shortcut that saves eleven seconds. Eleven! I had to tell someone.|Kofi found eleven seconds behind the market.
news|An old lady paid me in plums. Best day this week.|Kofi got paid in plums.""",
"lena":"""from|An island with one bridge. I looked at that bridge every day until I wanted to know why it stayed up.
family|Just my dad and me. He texts in full sentences and signs with his whole name.
home|A shared flat with four people, one fridge and a peace treaty.
child|I built bridges out of dry spaghetti. The record was eleven kilos, then it was dinner.
dream|To walk over something I designed and hear nobody mention it. That means it works.
fear|That I'm only good at things nobody pays for.
secret|I play under a second name, too. I'm sixth on my own list and I hate her.
regret|I let someone copy my whole project once. He got the better grade.
proud|Three hundred and twelve thousand points. On one coin and half a sandwich.
habit|I check how every chair's screwed together before I sit down.
dish|Instant noodles with an egg. It's cooking if there's an egg.
drink|That blue lemonade nobody can explain.
song|Old game music. Eight beeps and my heart's off.
colour|Neon green. My roommates say it isn't a personality.
spot|The third arcade machine from the left. The stick leans a little. So do I.
book|A history of bridges that fell down. It's a thriller!
season|Winter. No one can say you should be outside.
morning|What's that?
advice|Lose fast. Then you've got time for the round that counts.
laugh|My professor's phone rang in the exam. The ringtone was a goat.
*love|I once let somebody win. That's how I knew it was serious.
*money|I think in coins. A cinema ticket is nine games.
*games|A good game is a teacher that never gets tired of you.
*school|I like learning. It's the exams that take it personally.
*friendship|Friends are player two. The game's just better.
*future|I don't need a five-year plan. I need a five-year save file.
*sleep|Sleep's a loading screen. Annoying, but skip it and everything crashes.
*night|After midnight my brain gets a second life. Literally.
news|AAA was here! While I was in a lecture! They're four points behind me now.|Somebody's catching up with Lena's high score.
news|My model bridge held forty kilos. Then the professor sat on it.|Lena's professor sat on her bridge.
news|I explained tension to my roommate with a chewing gum. She got it. The gum didn't survive.|Lena explains engineering with chewing gum.
news|I got a ninety-one. I'm pretending I'm calm about it.|Lena got a ninety-one and is pretending to be calm.""",
"rafael":"""from|A river town that floods every ten years. You learn to draw what might be gone tomorrow.
family|A daughter who lives far off. She sends me photos and I send them back as drawings.
home|One room with north light and too many jars.
child|I drew on the school wall. They made me paint it over, and I found out I liked that too.
dream|To draw one line that needs nothing else.
fear|My hand shaking. It does, some mornings. I draw water on those days.
secret|I sign the good ones on the back, very small, with the name of who I was thinking of.
regret|I spent ten years painting what sold. Boats. So many boats.
proud|A boy I taught draws better than I do now. He doesn't know it. I should tell him.
habit|I squint. People think I disapprove. I'm only removing the details.
dish|Bread, tomato, salt. You can't improve it, I've tried.
drink|Red wine that costs less than the paper.
song|Rain in a gutter. If it must be music, a cello.
colour|Grey. There are more than two hundred, and nobody thanks them.
spot|The fountain, west side, an hour before dark.
book|An anatomy book with coffee rings. Mara's.
season|Late autumn. The trees finally show how they're built.
morning|I wake early and look at the ceiling. It's a good drawing already.
advice|Look longer than is comfortable. Then begin.
laugh|A pigeon sat still for me for twenty minutes. The mayor managed four.
*love|You know you love someone when you can draw the back of their head.
*money|Money is paper someone else drew on first.
*art|Art's just paying attention and leaving proof.
*work|I don't work. I wait, with a pencil.
*night|At night the city's all edges. Easier to draw, harder to believe.
*friendship|A friend's somebody who sits next to you and lets the quiet be.
*phones|People photograph the fountain and leave. They have it now, and never saw it.
*city|I've drawn this square three hundred times and it's never sat still.
news|I drew somebody today who cried and wouldn't say why. I gave them the picture.|Rafael gave a crying stranger their portrait.
news|I found a pencil from my school days in an old coat. It still writes better than the new ones.|Rafael found a pencil older than Lena.
news|My daughter called. She's coming in spring. I've already started tidying. It'll take until spring.|Rafael's daughter's coming to visit.
news|Two people argued about which of them my sketch showed. It was a horse.|Rafael drew a horse and two people claimed it.""",
"noor":"""from|A flat over a petrol station by the motorway. The night was always awake, so I was, too.
family|My mother reads the news to her plants. I come from a long line of broadcasters.
home|High up, facing east. I see the sun rise when I go to bed.
child|I interviewed my dolls. The bear had a lot to say about housing.
dream|One hour of radio with no words at all, and nobody switches off.
fear|Talking to nobody. The red light's on and every line is dark.
secret|I write down every caller's last sentence. There are four notebooks.
regret|I once cut off a man in the middle of his story because of the clock. He never rang again.
proud|A nurse told me the whole night shift listens. Quietly. Between bells.
habit|I lower my voice after dark. Even at the supermarket.
dish|Breakfast, at eight in the evening.
drink|Cardamom coffee. Strong enough to hold a spoon and an opinion.
song|Something with a slow bass and one voice that isn't trying.
colour|Dark blue with one light in it.
spot|The last seat upstairs on the night bus.
book|Short stories. They end before I do.
season|Winter. The nights are long and people talk more.
morning|I've met it. We don't get on.
advice|Leave a second of silence after someone stops talking. The true thing comes then.
laugh|A man rang to say what he saw from his window. It was me. He lives opposite.
*love|Love's when you tell somebody the boring parts and they ask what happened next.
*money|Radio pays in letters. The landlord prefers the other kind.
*music|I choose songs for one person every night. I never say who.
*night|Nobody lies well after two o'clock. It's my favourite thing about it.
*friendship|Some friends I've only heard. I'd know their breathing.
*sleep|Sleep is a rumour. I report on it.
*city|Four thousand windows, and behind every single one somebody thinks they're the only one awake.
*phones|A phone was made for voices. Everything else on it is noise.
news|The caller by the sea rang again. This time I heard a gull and a laugh.|Noor's silent caller laughed last night.
news|I played a song backwards by mistake. Three people wrote that it was my best choice yet.|Noor played a song backwards and got fan mail.
news|A child rang me at midnight to ask if the moon needs batteries. I said Priya would know.|A child asked Noor whether the moon needs batteries.
news|The studio lost power, so I just talked in the dark. Longest show I ever made.|Noor did a whole show in the dark.""",
"tomas":"""from|Here. The house with the blue door. I've been away twice and didn't care for it.
family|My father was skipper before me. My son's a dentist. The sea skips a generation.
home|Two rooms and a stove. The sea does the rest.
child|I fell in the harbour so often they hung a ladder there. It's still called Tomas's ladder.
dream|One more long trip, up north, where the water goes silver.
fear|Fog. Anyone who says different hasn't been in it.
secret|I get seasick in the first ten minutes. Forty years now. I just look stern.
regret|I never learned to say sorry quickly. My wife used to wait, and I'd bring fish.
proud|Forty years and everyone who went out with me came back.
habit|I knot things. Napkins, shoelaces, other people's shoelaces.
dish|Fish soup, second day. The first day's only practice.
drink|Black tea with something in it when it's cold. It's always cold.
song|The old hauling songs. They've got forty verses because the net's heavy.
colour|Teal. I painted the boat before I knew the word.
spot|End of the pier, when the lamp's just lit.
book|The tide table. It's never lied to me.
season|Early spring, when the water's still angry but the light forgives it.
morning|Four o'clock. You've got to be there before the wind is.
advice|Turn back while it still feels silly to.
laugh|A tourist asked me what time the island swims back. I said Tuesday.
*love|We were married thirty-one years. She laughed at me every day of it. I still hear it on calm water.
*money|A man with a boat has never got money. He's got a boat.
*sea|She's not cruel and she's not kind. She's big, that's all. You're the one who has to be careful.
*weather|My knee says rain by evening. The radio agrees, but the knee was first.
*animals|There's a gull who thinks he's my first mate. He's lazy, but he's loyal.
*friendship|Bea shouts at me about science and brings me cake. That's a friend.
*food|If it doesn't warm you, it's decoration.
*city|Downtown's all right. Too many corners. I like to see what's coming.
news|A seal followed the boat all the way in. Bea wants to know which kind. The nosy kind.|A seal followed Tomas home.
news|The engine ran the whole day without a cough. I don't trust it.|Tomas's engine worked, and now he's worried.
news|I pulled a chair out of the bay. A good one. I'm sitting on it now, mostly.|Tomas fished a chair out of the bay.
news|Somebody asked me to marry them. Not to me. To each other. Skippers can, apparently.|Tomas nearly married two people on the boat.""",
"yuki":"""from|A mountain town. I saw the sea at nineteen and never went back up.
family|My parents run a ski school. We've agreed not to discuss it.
home|A van with curtains. I can see three beaches from bed, depending on where I park.
child|I went down the stairs on a tea tray. Same feeling. Harder landing.
dream|To ride one wave without a single thought. Just once, the whole length.
fear|I'm not scared of big water. I'm scared of the day I don't want to go in.
secret|I talk to the sea before I paddle out. I say please.
regret|That wave seven winters ago. I turned round. I tell my pupils it was wise.
proud|A seventy-three-year-old stood up on her first day. I cried into my wetsuit.
habit|I'm barefoot. Restaurants have learned to live with it.
dish|Ramen after cold water. There's no better sentence.
drink|Hot barley tea from a dented flask.
song|Whatever the waves are doing. They're in seven-eight today.
colour|The green inside a wave, just before it closes.
spot|Out past the break, sitting on the board, waiting.
book|I read weather maps in bed. Romantic, no?
season|Winter. Best waves, fewest people.
morning|Before dawn. The water's flat black and it lets you in.
advice|Fall early. Then it's over and you can start learning.
laugh|My first pupil asked where the brakes were.
*love|You can't stand up on somebody else's wave. You can share the sunset, though.
*money|I need petrol, noodles and wax. Everything else owns you.
*sport|You're not beating anybody out there. It's the only sport where losing looks beautiful.
*sea|It never repeats itself, and it never apologises.
*sleep|In bed by nine. I'm the wildest person I know.
*weather|There's no bad weather, only impatient people.
*friendship|A friend waits on the beach with a dry towel and no questions.
*travel|I follow the wind. It's got terrible taste in towns.
news|I got stung by a jellyfish. Bea apologised on its behalf.|Yuki got stung, and Bea took the jellyfish's side.
news|The swell came in two hours early and I was the only one out. The only one!|Yuki had the whole sea to herself this morning.
news|One of my pupils stood up, screamed and fell off out of joy. Perfect score.|One of Yuki's pupils fell off out of sheer happiness.
news|The glued board has a new crack. It looks like a map. I'll follow it one day.|Yuki's famous yellow board has a new crack.""",
"bea":"""from|Two hundred kilometres inland. I read about the sea for ten years before I got wet.
family|My twin's an accountant. We both count things. Mine move.
home|A cottage with four tanks. My bed's in the way.
child|I had a pet snail called Admiral. He won every race he entered. One.
dream|To see the seagrass meadow from above, green all the way to the headland. I'll be old. Fine.
fear|That we write everything down perfectly and nobody reads it in time.
secret|I name the crabs. A scientist isn't supposed to. Number fourteen's Gregory.
regret|I corrected a child who said a whale was a big fish. She was so happy. I could have waited a day.
proud|We found a sea slug nobody had described. It's three millimetres long and I think about it daily.
habit|I turn stones over. And I always turn them back. Always!
dish|Anything without fins. I know too many of them.
drink|Ginger tea from a lab beaker. A clean one. Mostly.
song|Whale recordings at double speed. They sound like birds gossiping.
colour|The purple on the inside of a mussel shell.
spot|The rocks left of the pier at low tide.
book|A field guide with so many notes in it that it's mine now.
season|Spring tide. That's not a season, but it ought to be.
morning|Whenever the tide says. She's a strict boss.
advice|Get down on your knees and look. Nearly everything interesting is small.
laugh|A crab stole my pencil and held it up. Like a tiny general.
*love|Seahorses dance together every morning. I've had relationships with less effort.
*money|Our whole budget would buy one of those loud boats. Half of one.
*animals|An octopus has three hearts and still lives alone. I think about that a lot.
*sea|We've got better maps of the moon. It's right there and it's full!
*work|I've spent eleven years on one kind of grass. Ask me anything. Please.
*science|Science is saying 'I was wrong' and being delighted.
*friendship|Tomas is wrong about everything and he's never once been late to help.
*future|Thirty years for a meadow. That's why I like it. You've got to believe in people you'll never meet.
news|Gregory moved into a bottle cap today. I'm upset, but it suits him.|Bea's favourite crab moved into a bottle cap.
news|We planted four hundred blades of seagrass. My knees are now officially a habitat.|Bea planted four hundred blades of grass under water.
news|I measured Tomas's warm spot. It's actually warm. Don't tell him.|Bea measured Tomas's warm spot. He was right.
news|A school class came today. One boy asked whether fish get thirsty. I'm still thinking.|A boy asked Bea if fish get thirsty and she's still thinking.""",
"andre":"""from|An office on the ninth floor. Before that, a small town, but the office is what I escaped from.
family|My mother, eighty-one. She thinks the bar's a phase.
home|Above the boat shed. It smells of varnish and good decisions.
child|I sold lemonade and kept receipts. The signs were there.
dream|That somebody opens the green bottle one day, and it's for a reason.
fear|Closing time with nobody saying goodnight.
secret|I still do taxes. For Tomas, for Elio. At night. It relaxes me. Tell no one.
regret|I missed ten summers. I've got the payslips.
proud|Nobody's ever ordered a second drink here because they were sad. They got soup.
habit|I polish the same glass when I'm listening. It's very clean.
dish|Grilled sardines, lemon, fingers.
drink|The Low Tide. I'd be a poor barman otherwise.
song|Slow ones where the singer's clearly been through something.
colour|Lime green. Look at the counter.
spot|My own side of the bar, just when the first lamp comes on.
book|The guest book. Six years, one proposal, eleven poems, one phone number.
season|September. The tourists leave and the sea's still warm.
morning|I open at eleven. That's my whole reason for changing careers.
advice|If you hate Sunday evenings, it isn't the evening.
laugh|A man ordered 'something that tastes like my divorce'. I gave him water. He said: exactly.
*love|I've poured drinks for a thousand first dates. The good ones forget to finish them.
*money|I used to know what everybody earns. It never matched their faces.
*work|A good job is one you'd explain at a party without sighing.
*food|Feed people first. Then ask what's wrong.
*friendship|Friends are the ones who help stack the chairs.
*music|A slow song is just a fast one that trusts you.
*night|The best talks happen while you're already putting your coat on.
*future|I plan one evening ahead. After ten years of quarterly forecasts I've earned it.
news|Somebody asked about the green bottle again. I told them it was grandmother's perfume.|Andre told a customer the green bottle was perfume.
news|My mother visited. She rearranged the shelf by height. I can't find anything and it looks wonderful.|Andre's mother rearranged the whole bar.
news|The ice machine died, so everything's 'room temperature special' today.|Andre's ice machine died and he made it a special.
news|Somebody wrote a poem in the guest book about my soup. My soup! It rhymed with 'loop'.|There's a poem about Andre's soup.""",
"salome":"""from|A block of flats with one net in the yard. Whoever won stayed on. I stayed on.
family|Two older brothers. They never let me win. Best thing they ever did.
home|Small, tidy, eleven balls.
child|I raced the bus to school. The driver used to slow down at the corner. I thought I was fast for years.
dream|The Sandpipers in the national final. In the wrong shirts, against tall people, and we take it.
fear|My knee. I don't talk about the knee.
secret|I cry when we win. Never when we lose. The team thinks it's sweat.
regret|I shouted at a new girl in her first match. She plays for another club now. Very well.
proud|Nobody on my team apologises for a missed ball any more. They just say 'next'.
habit|I count steps. It's two hundred and twelve from here to the net.
dish|Rice, eggs, chilli. Every day. It's not boring, it's a system.
drink|Water. And one Low Tide after a win.
song|Drums. Just drums.
colour|White lines on sand.
spot|The service line, twenty-all.
book|I read our old match sheets. There's always a turning point, and you never notice it at the time.
season|Summer league. Everything else is warm-up.
morning|Run at five thirty. You can come. You won't.
advice|The next ball. Not the last one, not the final. The next one.
laugh|We won our first game because the other team went to the wrong beach.
*love|Someone who holds the ladder and doesn't tell you how to climb.
*money|We sell cake to pay for nets. We're the strongest bakery in the league.
*sport|Talent's a nice story. Turning up is the truth.
*sleep|Nine hours. It's training, only nobody claps.
*friendship|A team's a friendship with a timetable.
*work|I coach, I lift boxes, I sleep. It's a good life if you like stairs.
*games|Everything's a game if you keep score. I keep score.
*food|Eat like you've got something to do tomorrow.
news|We lost today. By two. I've thought about both of them.|The Sandpipers lost by two points and Salome remembers both.
news|The new girl served six in a row. I had to turn round so they wouldn't see my face.|Salome's new player's brilliant and Salome's pretending not to notice.
news|Somebody burst our best ball on a beach chair. Andre's holding a small ceremony.|Andre held a funeral for a volleyball.
news|I ran further than I ever have. By accident. I was angry at a bus.|Salome outran a bus out of spite.""",
"elio":"""from|The windy side of the bay. The washing never stayed on the line, so I had to learn something.
family|My mother sewed sails. I sew what's left of them.
home|A loft with a very long table. I sleep under it when I'm close to finishing something.
child|I tied a letter to a balloon every birthday. One came back, from a farmer. We still write.
dream|A kite so light that it goes up in no wind at all, just because somebody hoped.
fear|A still day that doesn't end.
secret|The woman with the binoculars married someone else. I made the kite for the wedding.
regret|I waited for the right wind to say something important. It came on a Tuesday, and I was asleep.
proud|There's a kite of mine at sea. It broke loose nine years ago and sailors still report it.
habit|I look up in the middle of sentences. I'm listening! I'm only looking up.
dish|Lentils. They're cheap and they don't mind waiting.
drink|Lemon water with too much sugar.
song|A string humming in a strong wind. It's nearly an E.
colour|Red against blue. You see it from across the bay. That was the point.
spot|The end of the sand, where nobody's hat is in danger.
book|An atlas of winds. They've all got names. Some of them are lovely.
season|March. The whole month's on my side.
morning|I wake up when the curtain moves.
advice|Hold on, but let out string.
laugh|A seagull tried to marry my best kite. It brought twigs for a week.
*love|You need the pull and the string. One alone is just weather.
*money|I trade. Tomas gives sails, Owen gives soup, Andre does something with my papers at night. I don't ask.
*art|A kite's a drawing that has to pass an exam.
*travel|My kites have been further than I have. They never send postcards.
*weather|People call it bad when it's only busy.
*friendship|Someone who runs with the kite while you hold the string. And falls over. And laughs.
*sea|The sea's just the sky with more opinions.
*future|I can't see round corners. I can feel which way the wind's turning, that's about all.
news|A swallow flew next to the blue kite for a whole minute. I think it was being polite.|A swallow and Elio's kite went flying together.
news|A fisherman saw my lost kite again. Off the north cape! Nine years!|Elio's runaway kite's been seen again.
news|I got a string so tangled that I've framed it.|Elio framed a knot.
news|A child asked me to make a kite in the shape of nothing. I'm on my fourth try.|Elio's building a kite shaped like nothing.""",
"juno":"""from|A farm with more stones than soil. My grandmother grew beans between them out of spite.
family|Grandmother raised me. She's ninety-one and still checks my hands for dirt. Clean's suspicious.
home|The shed over there, nearly. I do have a flat. The tomatoes live in it.
child|I had a funeral for every plant. Full speeches. The cactus had eighteen guests.
dream|Gardens on every roof you can see from here. I've counted. It's sixty-four roofs.
fear|Hail. Ten minutes and a year's gone.
secret|I take cuttings from fancy hotel lobbies. Small ones! They're better off with me.
regret|I moved away the summer my grandmother broke her hip. She said go. I shouldn't have believed her.
proud|A blackbird nests up here. Sixty floors. She chose us.
habit|I apologise when I prune.
dish|A tomato, still warm, standing up.
drink|Rainwater tea. The barrel's cleaner than your pipes.
song|I whistle. The basil likes waltzes, that's just a fact.
colour|The green of something that's one day old.
spot|Behind the big planter. There's a bucket there you can sit on. Don't tell guests.
book|Seed catalogues. Every page is a promise.
season|February. Nothing's happening, and everything is.
morning|I water before the sun sees me.
advice|Water less, look more.
laugh|A guest watered the plastic fern for a year. We never told him. He's so proud.
*love|You don't pull at a shoot to make it grow. Same thing.
*money|Compost's the only investment I understand.
*food|If you grew one carrot yourself, you'd never waste one again.
*animals|Worms! Nobody thanks them. I do, on Fridays.
*city|Every crack in the pavement's trying to be a meadow. I'm on its side.
*weather|I don't check the forecast. I check the ants.
*friendship|Friends and mint. Give them room and they take over. Good.
*future|Plant something slow. It makes you behave as if there'll be a later.
news|The blackbird's eggs hatched! Four! I've told everyone, including the lift.|Juno's blackbird has four chicks.
news|A palm put out a new leaf. I sent Dario a photo without a single word.|Juno sent Dario another picture of the palms he said would die.
news|Somebody picked my only peony. I'm not angry. I'm planning.|Somebody picked Juno's peony, and she's planning something.
news|I found a sunflower growing in the gutter on the fifty-eighth floor. Nobody planted it. Well.|There's a mystery sunflower in the gutter.""",
"marcus":"""from|A town with one jazz bar and one church. I was asked to leave both for tapping my foot.
family|A sister who still tells people about the smoked cake.
home|Books, one armchair, no television. Guests find it alarming.
child|I collected secrets. I had a tin for them. Paper slips. I never read one aloud.
dream|A bar with seven seats and no sign. You'd find it if you needed it.
fear|Repeating a story to the person who told it to me.
secret|The drink on Celeste's piano. That's all I'm saying, and I haven't said it.
regret|I knew something once and kept it to myself. It would have spared somebody a year.
proud|In fifteen years I've never written an order down.
habit|I line things up. Bottles, coins, people.
dish|An omelette at two in the morning, made by somebody who isn't me.
drink|Whatever's in the glass when the last guest has gone. Usually water.
song|A piano, a brush on a snare, and somebody's glass being put down at the right time.
colour|Amber, held up to a lamp.
spot|Third stool from the left, when I'm off duty. The light's kind there.
book|Detective novels. I read the last page first. I like to watch them lie.
season|The first evening you can hear the city from up here with the doors open.
morning|I'm told it happens daily.
advice|Listen to what people order after they've changed their mind.
laugh|Someone tipped me with a chess piece. A week later somebody else tipped me the same one's twin.
*love|Eight yeses out of nine. I'd still ask in private.
*money|The big tippers were waiters once. Always.
*music|Jazz is what happens when people listen to each other. Try it at dinner.
*night|By midnight everybody's either honest or tired. Same face.
*friendship|A friend keeps your secret and also tells you when it's gone stale.
*work|I'm paid to pour. What I do is wait with people.
*phones|A phone on the counter's a third person nobody invited.
*city|From up here it looks like a circuit board that somebody loves.
news|A tenth proposal tonight. She asked him. He dropped the olive.|There was a proposal at Marcus's bar. She asked.
news|Somebody returned a glass they stole eleven years ago. With a letter. I put it back on the shelf.|Someone brought back a glass they stole eleven years ago.
news|A guest ordered nothing for three hours and left a huge tip. Best conversation I've never had.|Marcus had a guest who sat for three hours and said nothing.
news|I heard something about someone today. That's all you get.|Marcus knows something, and he's unbearable about it.""",
"priya":"""from|A city so bright that I saw my first real star at eleven. I was furious nobody had mentioned it.
family|My parents wanted a doctor. They've got one. Just the wrong kind for their knees.
home|Top floor. Blackout curtains by day, open windows by night. My neighbours think I'm a bat.
child|I turned off the fuse for the whole street once. To see the Milky Way. It worked. I was grounded until spring.
dream|One night with every lamp in the city off. Ten minutes. People would talk about it for the rest of their lives.
fear|That we're alone. And, on some nights, that we aren't.
secret|I make wishes on satellites. I know exactly what they are. I do it anyway.
regret|I worked through my best friend's wedding. The data was cloudy. Of course it was.
proud|There's a rock out there with my catalogue number on it. It's the size of a tram and it's mine.
habit|I walk into things. I'm looking up.
dish|Lemon rice, cold, from the box, at three in the morning.
drink|Tea with so much milk that my colleagues leave the room.
song|Radio noise from Jupiter. It sounds like surf. Yuki agrees.
colour|Black isn't empty. If you wait, it's the fullest one there is.
spot|Beside the pool, lying down, with the lights behind you.
book|A star atlas from 1890. There are mistakes in it. They're beautiful.
season|Winter. The air's hard and clear, and Orion's back from holiday.
morning|I say goodnight to it.
advice|Let your eyes get used to the dark. Twenty minutes. It works for most things.
laugh|I spent a week on a strange signal. It was the microwave.
*love|Two stars going round each other don't fall in. They keep missing. For billions of years. Isn't that nice?
*money|My telescope costs less per person than one cup of coffee. Nobody tells you that.
*science|The best sentence in science isn't 'eureka'. It's 'hm, that's odd'.
*night|People think the night begins when the sun goes. It begins when you turn off the light.
*future|In five billion years the sun swells up. Until then, water your plants.
*friendship|Friends are the ones who come out in slippers when you shout 'quick, look'.
*city|I love it. I just wish it had a switch.
*luck|I don't believe in horoscopes. I'm a typical Scorpio about that.
news|The comet's position fits! Three nights in a row! I'm not getting excited. I'm shaking.|Priya's comet looks real. She's shaking.
news|I got one clear hour, and a drone parked itself in front of Saturn.|A drone parked itself in front of Priya's Saturn.
news|A little girl asked me who switches the stars on. I said: you do, by looking.|Priya told a little girl that she switches the stars on herself.
news|I wrote to eleven observatories. Nine answered. One sent a cake recipe by mistake.|An observatory sent Priya a cake recipe.""",
"dario":"""from|A town built by one bad architect. I took it personally.
family|Divorced, amicably. She kept the house. I'd designed it, so I understood.
home|A rented flat with a sloping floor. I'm the only person who hasn't complained. Out loud.
child|I drew floor plans of the houses my friends would have. They've all moved into worse ones.
dream|A tram stop with a proper bench. Shade in summer, no wind in winter, a hook for a bag.
fear|To be remembered for the lobby.
secret|I got the wind wrong on purpose. If I'd said the palms would live, they'd have cut the budget for the walls that save them.
regret|I took the prize speech too long. I forgot to thank the bricklayers.
proud|People touch the railing up here without noticing. I spent four months on that railing.
habit|I knock on walls. You learn a lot. They don't lie, it's the ceilings that lie.
dish|Pasta with nothing. It shows you who the cook is.
drink|Espresso. One sip, one thought.
song|A fugue. Everything's holding something up.
colour|Concrete after rain.
spot|The north railing. You can see eleven of my mistakes from there.
book|A book about stairs. Only stairs. It's gripping.
season|Any with long shadows.
morning|I draw from six to eight. After that people start having ideas.
advice|Take one thing away. Then one more. Stop when it hurts.
laugh|A critic called my best building 'modest'. I had it framed. It's crooked.
*love|One leaves the light on for someone. That's architecture, too.
*money|They always have money for marble and never for benches.
*art|A building's the only artwork you can't refuse to look at. So behave.
*city|A good city lets you sit down without buying anything.
*work|I've sat through nine hundred meetings to get six buildings. A fair price, on Tuesdays.
*friendship|Juno insults me with palm trees. I've grown very fond of it.
*future|Build it so that somebody can change it. They'll do it anyway.
*weather|Wind's the client nobody invites to the meeting.
news|They've asked me about the tram stop. The tram stop! I said I'd think about it. I ran home.|The city's interested in Dario's tram stop.
news|I found a crack in the lobby. It's rather beautiful. I'm not reporting it until Monday.|There's a crack in Dario's lobby and he likes it.
news|A child asked me why there are no slides instead of stairs. I had no answer. None.|A child defeated Dario over slides.
news|Juno sent me a leaf. In the post. No letter.|Juno posted Dario a palm leaf.""",
"celeste":"""from|A house where nobody spoke at breakfast. So I learned to play.
family|My mother was a pianist. She corrected my breathing.
home|One room for me, one for the violin. Hers has the better climate.
child|I practised in the bathroom. The tiles forgave me.
dream|To play one piece so quietly that people aren't sure when it ended.
fear|My own recordings.
secret|I pretend I don't care who leaves that drink on the piano. I look round every single time.
regret|I turned down a concert because the hall was ugly. Those people had waited two years.
proud|A man who's lost his hearing comes to every concert. He puts his hand on the wood.
habit|I hear pitch in everything. The lift's an F sharp. It's nearly unbearable.
dish|A pear, a knife, a plate. Nothing on the side.
drink|Whatever's on the piano. It's always right.
song|The slow movement. In almost anything, the slow movement.
colour|Black. It lets the hands speak.
spot|By the pool before the guests come. The water keeps very good time.
book|Letters. Other people's. The published kind, I'm not a monster.
season|Winter halls. Coats, coughs, and then suddenly nothing.
morning|Scales. An hour. It's like washing.
advice|Don't play louder when they aren't listening. Play softer.
laugh|A string broke in the finale and hit the mayor. He clapped.
*love|A duet's not two people playing. It's two people waiting.
*money|My violin's insured for more than I am. We've both accepted it.
*music|It's the only thing I know that's gone the moment it's finished. That's why one listens.
*sleep|I sleep like a string. Tight, and a little sharp.
*night|At night the hall's empty and still a bit warm. I love that more than applause.
*friendship|Few. Tuned often.
*phones|They film the encore. Who for? They were here.
*city|It hums a low B flat. You'll never un-hear it now, I'm sorry.
news|I played one wrong note. One. Nobody noticed. I've thought about it for nine hours.|Celeste played one wrong note, and she's in mourning.
news|The drink came again. With a slice of pear this time. Someone knows me.|Somebody put pear in Celeste's drink.
news|A child asked me whether the violin was sad or whether I was. I said: we take turns.|A child asked Celeste if the violin was sad.
news|I swam before sunrise. The whole city was reflected, and I broke it.|Celeste swims on the roof before sunrise.""",
"owen":"""from|A pub kitchen. Quite literally. My mum went into labour next to the potatoes.
family|Big one. Loud one. We communicate by passing dishes.
home|Tiny kitchen, giant pot, one chair. I eat standing up anyway.
child|I put mustard on everything to see what'd happen. Porridge. That's what happened.
dream|A long table down the middle of the street. Everybody brings a chair and nobody pays.
fear|A quiet dining room. Forks down, nobody talking.
secret|The secret ingredient's a spoon of the coffee from downtown. Mara doesn't know. Or she does.
regret|I left my first job without thanking the old dishwasher. He taught me everything.
proud|A man said my bread tasted like his childhood. We both had to go outside.
habit|I feed people when I don't know what to say. You'll have noticed the biscuits.
dish|Bread and butter. If either one's bad, I don't trust you with a sauce.
drink|A cold beer after service. One. It's never tasted like that at any other time.
song|Whatever the kitchen radio gets. It only gets one station and it's Noor.
colour|Golden brown. That's a colour and a life goal.
spot|By the herbs behind the kitchen. Juno lets me steal thyme.
book|My gran's recipe book. All the amounts are 'enough'.
season|Tomato season. I'm unbearable and I'm not sorry.
morning|Market at five. They keep the ugly tomatoes for me. The ugly ones are best.
advice|Salt earlier than you think. Say sorry earlier, too.
laugh|I set off the fire alarm with a salad. Don't ask.
*love|You cook for one person and hope they come back for seconds.
*money|If I counted what I give away I'd have to stop. So I don't count.
*food|A recipe's a rumour. You've got to check it yourself.
*work|Fourteen hours on my feet, burns up to the elbow, and I'd be sad if you took it away.
*friendship|Friends do the washing-up without being asked.
*animals|There's a one-eyed cat at the market who gets better fish than my guests.
*sleep|I dream in orders. 'Two soup, one moon, no onions.'
*music|A good kitchen has a rhythm. Chop, hiss, swear, plate.
news|The soup pot's got a dent. Four years and now a dent. I took a moment.|Owen's soup pot has a dent, and he took a moment.
news|A critic came. In a false beard. I sent him extra bread and a comb.|A critic in a false beard ate at Owen's.
news|I dropped forty eggs. So tonight, my friend, is omelette night.|Owen dropped forty eggs, so it's omelette night.
news|Somebody asked for the recipe of the burnt cake. The burnt one! I've got a classic on my hands.|People are asking Owen for the burnt cake again."""}

static var _read := {}

static func of(id: String) -> Dictionary:
	if not _read.has(id):
		var made := {"news":[]}
		for line: String in LIFE.get(id,"").split("\n",false):
			var parts := line.split("|")
			if parts[0] == "news":
				made.news.append([parts[1],parts[2]])
			else:
				made[parts[0]] = parts[1]
		_read[id] = made
	return _read[id]

## What happened to them today: the same thing all day, another one tomorrow.
static func today(id: String, day: int) -> Array:
	var all: Array = of(id).news
	return all[posmod(hash(id)+day,all.size())] if all else []
