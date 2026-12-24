extends RefCounted
## The people who live in the city. They are written characters, never players.
## likes / night: hangout tags they favour by day and after dark.
## top, bottom: garment ids, worn when that garment exists for their model.
## paint: colours for their own shirt, trousers and hair; skin: tint multiplier.
## talk: need = friendship level that opens it; ask = [reply, answer, points].

const DOWNTOWN := [
	{"id":"mara","name":"Mara","job":"Barista at Café Sol","model":"female","top":"knit_sweater","bottom":"wide_trousers","worn":{},
	"paint":{"hair":"6b3320"},"skin":Vector3(1.04,1.0,.97),"likes":["cafe","terrace"],"night":["plaza","club"],
	"hello":{"morning":"You're up early. The first pot is always the honest one.","day":"Lunch rush is over. I can finally hear the fountain again.","evening":"I only pour decaf after six. House rule, and I break it daily.","night":"Café's closed, but my feet haven't noticed yet."},
	"doing":{"sit":"Pull up a chair. I'm on a break and I refuse to feel bad about it.","dance":"If a customer asks, I was never here."},
	"friend":"There you are! I kept the good table free, just in case.","bye":"Go on, then. Mind the wet floor.",
	"talk":[{"title":"The café","need":0,"say":"People think the beans matter most. It's the water. This city has moody water.","ask":[["How do you fix moody water?","Patience, and a filter older than I am. We talk to it on Mondays.",2],["I just want something strong.","Strong is easy. Kind and strong, that takes practice.",1]]},
	{"title":"The regulars","need":1,"say":"Rafael pays me in sketches when he's short. I've got forty-one of my own elbow.","ask":[["You should hang them up.","A whole wall of elbows... You know what? Yes.",2],["He owes you real money.","He owes me one good portrait. I can wait.",1]]},
	{"title":"Her plan","need":2,"say":"Don't spread it around, but I'm saving for a second place. On the pier. Two stools, one window.","ask":[["I'd be there every week.","Then stool number two is yours. I'll scratch your initial in it.",2],["Is two stools enough?","It's a feature. Nobody gets ignored at a two-stool bar.",1]]}]},
	{"id":"theo","name":"Theo","job":"Resident DJ, After Dark","dye":"Graphite","model":"male","top":"hoodie","bottom":"cargo_trousers","worn":{"head":"headphones"},
	"paint":{"top":"6a4bb0","bottom":"2a2a30"},"skin":Vector3(.80,.70,.64),"likes":["plaza","luma"],"night":["club"],
	"hello":{"morning":"Morning? No. This is just very late.","day":"I'm collecting sounds. That scooter over there is a perfect F sharp.","evening":"Doors are open. The floor's warming up, and so am I.","night":"Hear that low end? That's what a good wall is for."},
	"doing":{"sit":"Resting my ears. They're the only instrument I can't replace.","dance":"I'm testing the floor. Professionally."},
	"friend":"My favourite pair of ears! I've got something unfinished to play you.","bye":"Stay on the beat.",
	"talk":[{"title":"His sets","need":0,"say":"One hundred and twenty beats a minute. Any faster and people stop smiling, they just survive.","ask":[["What do you open with?","Rain on a tin roof, then a bass note under it. Everyone looks up.",2],["I dance off the beat.","So does half of jazz. Do it on purpose and it's yours.",1]]},
	{"title":"The mirror ball","need":1,"say":"That ball hung in a ferry ballroom once. Every scratch on it is somebody's best night.","ask":[["Which scratch is yours?","The long one. I hit it with a broom, dancing. I was nine.",2],["It could use a polish.","Polish it and you wipe off the ferry. Never.",1]]},
	{"title":"The unfinished track","need":2,"say":"It's called 'Last Tram'. It ends too early every time I play it.","ask":[["Maybe that's the ending.","...It stops when the tram leaves. Oh, that's annoying. You're right.",2],["Add another verse.","I tried. The verse knew it wasn't invited.",1]]}]},
	{"id":"ines","name":"Ines","job":"Stylist at Luma","model":"female","top":"long_coat","bottom":"wide_trousers","worn":{"eyes":"sunglasses"},
	"paint":{"hair":"1d1a20","bottom":"8d7a63"},"skin":Vector3(.92,.84,.79),"likes":["luma","terrace"],"night":["club","plaza"],
	"hello":{"morning":"Good morning. I've already changed the window twice.","day":"Daylight is the only mirror that doesn't flatter. Useful, no?","evening":"This is the hour when everybody's coat looks expensive.","night":"At night you dress for the lamps, not the weather."},
	"doing":{"sit":"I'm watching sleeves go by. It's research.","dance":"A hem has to survive this. That's the real test."},
	"friend":"Ah, my favourite client who never lets me choose. Hello, you.","bye":"Shoulders back. There. Perfect.",
	"talk":[{"title":"Style advice","need":0,"say":"Wear one thing you love and let the rest be quiet. Most people do the opposite.","ask":[["What should I love today?","A colour. Pick the one you noticed first this morning.",2],["I dress in the dark.","Then own fewer things, all of them good. Darkness solved.",1]]},
	{"title":"The mannequins","need":1,"say":"They have names. The left one is Odette and she can't stand the right one.","ask":[["What did he do?","He wore her coat to the summer show. In front of buyers.",2],["You work too much.","They said the same thing. I trust them more than you.",1]]},
	{"title":"The first coat","need":2,"say":"I sewed my first coat from a hotel curtain. It had a tassel. I was unstoppable.","ask":[["Do you still have it?","It hangs behind the till, where I can see it on bad days.",2],["Did the hotel notice?","They sent a bill and an order for two more.",1]]}]},
	{"id":"kofi","name":"Kofi","job":"Scooter courier","dye":"Navy","model":"male","top":"varsity_jacket","bottom":"joggers","worn":{"head":"cap","back":"backpack"},
	"paint":{"top":"d2902f","bottom":"3a4048"},"skin":Vector3(.66,.54,.48),"likes":["pier","plaza"],"night":["pier","club"],
	"hello":{"morning":"Eleven parcels before nine. New record, and nobody clapped.","day":"Quick break. The scooter's sulking in the sun.","evening":"Last run's done. Now the streets belong to people who stroll.","night":"I know every shortcut in this city. At night they're even shorter."},
	"doing":{"sit":"Two minutes. My knees asked nicely.","dance":"Same as traffic. Find the gap, take the gap."},
	"friend":"Hey, it's you! Need anything carried? For you it's free.","bye":"Got to roll. Watch the kerb!",
	"talk":[{"title":"The job","need":0,"say":"Strangest delivery this week? One lemon. Gift-wrapped. With a card.","ask":[["What did the card say?","'You were right.' I've thought about it for days.",2],["Did it arrive safely?","Not a scratch. I rode like it was glass.",1]]},
	{"title":"The scooters","need":1,"say":"The cream one is called Biscuit. The other one hasn't earned a name yet.","ask":[["How does it earn one?","It has to get me home once when I didn't deserve it.",2],["Call it Toast.","Biscuit and Toast... The dispatcher's going to hate that. Done.",1]]},
	{"title":"The big ride","need":2,"say":"I want to ride the whole coast road in one day. Sunrise to sunrise, no parcels.","ask":[["What's stopping you?","I kept waiting for a reason. I think you just asked it.",2],["Take a spare battery.","Two spares and a lemon. For luck.",1]]}]},
	{"id":"lena","name":"Lena","job":"Student and arcade champion","model":"female","top":"hoodie","bottom":"cargo_trousers","worn":{"back":"backpack"},
	"paint":{"hair":"96693f"},"skin":Vector3(1.08,1.02,1.0),"likes":["club","plaza"],"night":["club","bench"],
	"hello":{"morning":"Lecture in ten minutes. It's fifteen minutes away. Hi.","day":"I'm studying. Look how hard I'm studying next to this arcade.","evening":"My high score is still up. I checked. Twice.","night":"One more round, then sleep. That's what I said last round too."},
	"doing":{"sit":"I'm reading the same page for the fourth time. Please interrupt me.","dance":"My thumbs needed a rest, so now it's everything else's turn."},
	"friend":"Player two has arrived! I saved you the good joystick.","bye":"Okay, okay, homework. Bye!",
	"talk":[{"title":"The high score","need":0,"say":"The trick isn't speed. The trick is that the third wave always blinks before it turns.","ask":[["Teach me sometime?","Deal. Lesson one: stop gripping it like a handrail.",2],["That sounds like cheating.","It's called observation. My professor would weep with joy.",1]]},
	{"title":"Her studies","need":1,"say":"Bridge engineering. Everyone laughs until they need to get across something.","ask":[["Which bridge is your favourite?","The ugly one by the tram depot. Eighty years and it's never complained.",2],["Build one to the beach.","I've drawn it! It's impossible! I love it!",1]]},
	{"title":"The rival","need":2,"say":"Somebody signs the score list as 'AAA'. They're nine points behind me. Nine!","ask":[["Maybe it's Theo.","...He does leave the club with sore thumbs. Oh, that sneaky man.",2],["Let them win once.","I respect you, but no. Absolutely not.",1]]}]},
	{"id":"rafael","name":"Rafael","job":"Sketch artist","model":"male","top":"oxford_shirt","bottom":"wide_trousers","worn":{},
	"paint":{"top":"e6ddcb","bottom":"6b5a45","hair":"6d6a68"},"skin":Vector3(1.0,.95,.92),"likes":["bench","plaza","terrace"],"night":["terrace","cafe"],
	"hello":{"morning":"Hold still a moment... no? It's fine. Morning people never do.","day":"The shadows are too short to draw. I'm only pretending to work.","evening":"This light! Ten minutes of it, then it's gone. Talk to me quickly.","night":"I draw the lit windows and make up who's behind them."},
	"doing":{"sit":"Sit if you like. I'm drawing the bench across from this one.","dance":"I'm drawing with my feet. Nobody will buy this either."},
	"friend":"My favourite profile. I've finally got your nose right, I think.","bye":"Until the next page.",
	"talk":[{"title":"His drawings","need":0,"say":"I've drawn that fountain three hundred times. It has never looked the same, and neither have I.","ask":[["Which one is the best?","Number eighty-eight. A pigeon sat on it. The pigeon made it.",2],["Why not draw something else?","I did, once. I missed the fountain.",1]]},
	{"title":"Drawing people","need":1,"say":"Never start with the eyes. Start with how someone's standing. Eyes lie, knees don't.","ask":[["What do my knees say?","That you're in no hurry for once. Keep them.",2],["That's a bit unsettling.","A little, yes. That's why I sell landscapes.",1]]},
	{"title":"The lost book","need":2,"say":"I left a full sketchbook on the last tram years ago. I still look at the seat every time.","ask":[["Someone kept it. I'm sure.","I like that. Someone out there has the whole city in 1:50.",2],["Draw it again from memory.","I am. It's coming out kinder this time.",1]]}]},
	{"id":"noor","name":"Noor","job":"Late-night radio host","model":"female","top":"biker_jacket","bottom":"","worn":{"head":"headphones"},
	"paint":{"hair":"241c2c","bottom":"3b3550"},"skin":Vector3(.86,.76,.70),"likes":["terrace","cafe"],"night":["bench","plaza","pier"],
	"hello":{"morning":"I've just finished work. Is this breakfast or dinner? Nobody can tell me.","day":"I'm awake before noon. Mark it in the calendar.","evening":"On air in a few hours. Say something interesting and I might quote you.","night":"This is my hour. The whole city lowers its voice."},
	"doing":{"sit":"Listen. Fountain, tram, somebody laughing. That's tonight's opening.","dance":"Radio people do have bodies. Surprise."},
	"friend":"My best anonymous source! Come here, what have you heard?","bye":"You've been listening to Noor. Goodnight, whatever time it is.",
	"talk":[{"title":"The show","need":0,"say":"It's called 'Windows Open'. People call in and tell me what they can see from where they are.","ask":[["What's the best view so far?","A baker who sees the first tram and the last star at once.",2],["Does anyone tell the truth?","At three in the morning? Almost only the truth.",1]]},
	{"title":"The quiet caller","need":1,"say":"Someone phones every Thursday and just holds the receiver out to the sea. A full minute.","ask":[["Do you let it run?","Every time. It's the most popular minute I have.",2],["Do you know who it is?","I have a guess. I'd never spoil it by asking.",1]]},
	{"title":"Your view","need":2,"say":"You've never called in. What do you see when you look out of your window?","ask":[["A place I'm starting to know.","Oh, that's good. That's tonight's last line. Thank you.",2],["Mostly my own reflection.","Then open it. That's the entire idea of the show.",1]]}]}]

const COAST := [
	{"id":"tomas","name":"Tomas","job":"Skipper of the little teal boat","model":"male","top":"knit_sweater","bottom":"straight_jeans","worn":{"head":"cap"},
	"paint":{"top":"24486b","bottom":"c9b590"},"skin":Vector3(.95,.86,.80),"likes":["pier","bench","walk"],"night":["fire","pier"],
	"hello":{"morning":"Flat water. She'll hold until about eleven.","day":"The wind's coming round. You can smell it before you feel it.","evening":"Red sky. Good. I like it when the sky keeps a promise.","night":"The bay's asleep. Keep your voice down, it wakes the gulls."},
	"doing":{"sit":"I'm not resting. I'm listening to the ropes.","dance":"On a boat this would count as falling."},
	"friend":"Permission to come aboard, granted for life. Good to see you.","bye":"Fair winds. Don't run on the planks.",
	"talk":[{"title":"The boat","need":0,"say":"She's called Patience. The engine is where the name comes from.","ask":[["Have you had her long?","Since before the pier had lamps. She was green then. So was I.",2],["Is she fast?","No. That's how you see things.",1]]},
	{"title":"The bay","need":1,"say":"Out past the headland there's a spot where the water turns warm for ten metres. Nobody knows why.","ask":[["Not even Bea?","Bea has four theories and a thermometer. The bay has one secret.",2],["Take me there one day.","When the wind's from the south. I'll whistle.",1]]},
	{"title":"The lamp","need":2,"say":"I light the pier lantern myself. There's a switch now, but my father lit it, so.","ask":[["What was he like?","Quiet. He taught me knots so we'd have something to say.",2],["Can I light it with you?","Tonight, then. You hold the match, I'll tell you when.",1]]}]},
	{"id":"yuki","name":"Yuki","job":"Surf teacher","model":"female","top":"","bottom":"cargo_trousers","worn":{"eyes":"sunglasses"},
	"paint":{"top":"f0684f","hair":"7a5434"},"skin":Vector3(1.0,.92,.86),"likes":["surf","sand","lounger"],"night":["fire","bar"],
	"hello":{"morning":"Dawn session's done. I've had my best hour already.","day":"Small waves, big sun. Beginner weather. Want a board?","evening":"Glass-off! When the wind drops, the sea goes smooth as a plate.","night":"Never surf at night. I'm obliged to say that. I've done it twice."},
	"doing":{"sit":"Horizontal between lessons. Very important.","dance":"It's all in the hips. Same as a cutback."},
	"friend":"Board buddy! The red one's been asking about you.","bye":"See you in the water.",
	"talk":[{"title":"Learning to surf","need":0,"say":"First lesson takes place on the sand. Everyone hates it. Everyone thanks me later.","ask":[["What's lesson two?","Falling off nicely. It takes longer than standing up.",2],["I'd rather watch.","Watching is lesson zero. You've passed.",1]]},
	{"title":"The boards","need":1,"say":"The yellow one snapped in half in a storm. I glued it. Now it turns better than before.","ask":[["Things mend stronger.","Boards do. People too, if you clamp them long enough.",2],["I'd have bought a new one.","And miss knowing exactly where it broke? Never.",1]]},
	{"title":"The big wave","need":2,"say":"There was one wave, seven winters ago. I didn't take it. I still hear it.","ask":[["You'd take the next one.","I would. That's the difference seven winters make.",2],["Maybe you were right not to.","Maybe. The sea never tells you. Rude, honestly.",1]]}]},
	{"id":"bea","name":"Bea","job":"Marine biologist","model":"female","top":"oxford_shirt","bottom":"straight_jeans","worn":{"back":"backpack"},
	"paint":{"top":"8fb7a4","bottom":"b8a98a","hair":"3a2018"},"skin":Vector3(.72,.60,.54),"likes":["sand","pier","walk"],"night":["fire","pier"],
	"hello":{"morning":"Low tide! Watch your feet, there are entire cities down there.","day":"I'm counting crabs. Four hundred and twelve. No, that one moved. Again.","evening":"The night shift is coming out. Look near the rocks.","night":"If the foam glows, don't shout. It's plankton, and it's shy."},
	"doing":{"sit":"Writing up my notes. They're mostly sand by now.","dance":"This is roughly how a lobster greets a neighbour."},
	"friend":"I named a crab after you. It's a compliment. He's very brave.","bye":"Step lightly!",
	"talk":[{"title":"The crabs","need":0,"say":"They swap shells in a queue, biggest to smallest. Politer than the tram.","ask":[["Who organises it?","Nobody. They just wait until everyone fits. Imagine that.",2],["Do they bite?","Only opinions and careless toes.",1]]},
	{"title":"The warm spot","need":1,"say":"Did Tomas tell you about his warm patch of sea? He tells everyone. It drives me up the wall.","ask":[["What's your theory?","A spring under the seabed. Or he's steering in circles. Both are possible.",2],["Let it stay a mystery.","I'm a scientist. That sentence hurts me physically.",1]]},
	{"title":"The seagrass","need":2,"say":"We're replanting the meadow by hand, one blade at a time. It'll take thirty years.","ask":[["Then plant one for me.","Row nine, third from the left. I'll send you its picture.",2],["That's a long wait.","It is. The fish have already moved in, though.",1]]}]},
	{"id":"andre","name":"Andre","job":"Runs the Tide Club bar","model":"male","top":"oxford_shirt","bottom":"cargo_trousers","worn":{},
	"paint":{"top":"f2ead8","bottom":"26475a"},"skin":Vector3(.60,.47,.41),"likes":["bar","sofa"],"night":["bar","fire"],
	"hello":{"morning":"We open at ten. You can sit, but the lemons are still asleep.","day":"Something cold? The ice is winning today, but only just.","evening":"Best seat in the city, and it's the one facing the sun.","night":"The lamps are low, the glasses are clean. My favourite part."},
	"doing":{"sit":"Five minutes on the customer side. It's a different world.","dance":"The music's too good to stand behind a counter."},
	"friend":"The usual! I don't know what it is yet, but we'll find it together.","bye":"Mind the step, there's sand on it. There's sand on everything.",
	"talk":[{"title":"House special","need":0,"say":"The Low Tide. Grapefruit, salt, a leaf of basil. It tastes like leaving work early.","ask":[["One Low Tide, please.","Coming up. Close your eyes for the first sip. House rule.",2],["Got anything without salt?","At the seaside? I can give you a straw and some sympathy.",1]]},
	{"title":"The bottles","need":1,"say":"The green one on the top shelf has never been opened. Nobody knows who put it there.","ask":[["Never open it.","Exactly. It's holding the shelf up, spiritually.",2],["Aren't you curious?","Every single night. That's why it works.",1]]},
	{"title":"Before the bar","need":2,"say":"I used to be a tax adviser. A very good one. I smiled about twice a year.","ask":[["What changed?","A client paid me with a week at the beach. I sent back the receipt and stayed.",2],["You must be great with the bills.","The accounts are flawless. The accounts are art.",1]]}]},
	{"id":"salome","name":"Salome","job":"Volleyball captain","model":"female","top":"varsity_jacket","bottom":"joggers","worn":{"head":"cap"},
	"paint":{"top":"2f7f86","bottom":"23262f","hair":"17151a"},"skin":Vector3(.64,.52,.46),"likes":["net","sand"],"night":["bar","fire"],
	"hello":{"morning":"Warm-up time. Three laps to the rocks and back. You in?","day":"We're one short. We're always one short. Look at you, two arms!","evening":"Loser buys the lemonade. I haven't paid since spring.","night":"I can hear the net humming. That means wind tomorrow."},
	"doing":{"sit":"Captain's timeout. Thirty seconds. Maybe three hundred.","dance":"Footwork drill. Don't tell the team it's fun."},
	"friend":"My secret weapon! Did you stretch? You didn't stretch.","bye":"Keep your eyes on the ball. In life too.",
	"talk":[{"title":"The team","need":0,"say":"We're the Sandpipers. Small birds, terrible tempers, excellent defence.","ask":[["When's the next match?","Sunday. We face the Harbour Herons, and they cheat with their height.",2],["I'm awful at sports.","Good, no bad habits. I can work with awful.",1]]},
	{"title":"The serve","need":1,"say":"Everyone wants the smash. Matches are won by whoever serves calmly when it's twenty-all.","ask":[["How do you stay calm?","I count the net squares. By the ninth I'm made of stone.",2],["I'd panic.","So did I. Then I got bored of it.",1]]},
	{"title":"The trophy","need":2,"say":"Our trophy is a teapot. The real one got lost at sea. Long story. Andre's boat race.","ask":[["A teapot is better.","It pours! What other trophy pours?",2],["You should dive for it.","Bea says a crab family lives in it now. They earned it.",1]]}]},
	{"id":"elio","name":"Elio","job":"Kite maker","model":"male","top":"denim_jacket","bottom":"wide_trousers","worn":{"eyes":"sunglasses"},
	"paint":{"top":"b5483a","bottom":"e2d6bd","hair":"8d6a44"},"skin":Vector3(1.05,1.0,.98),"likes":["walk","sofa","net"],"night":["fire","sofa"],
	"hello":{"morning":"No wind yet. I'm trying to look patient.","day":"See that gust on the water? I had a kite for that one. At home.","evening":"The breeze turns at sunset. For five minutes everything flies.","night":"I hung a lantern on a kite once. The coastguard was not amused."},
	"doing":{"sit":"I'm thinking about string. There's a lot to think about.","dance":"I'm just the tail. The music's doing the flying."},
	"friend":"You came! Hold this end. It's always good to have someone hold the other end.","bye":"Look up now and then.",
	"talk":[{"title":"The kites","need":0,"say":"A kite needs something to pull against. Cut the string and it doesn't fly off. It falls.","ask":[["That sounds like advice.","It's mostly physics. But you may borrow it.",2],["What's your best one?","A whale, four metres long. Children scream. The good kind.",1]]},
	{"title":"Paper or silk","need":1,"say":"I make them from old sails. Tomas gives me the torn ones. They already know the wind.","ask":[["They've had practice.","Yes! Precisely! A sail that's retired but not finished.",2],["Isn't plastic easier?","Easier to make. Harder to love.",1]]},
	{"title":"The first flight","need":2,"say":"I made my first kite to send a letter to somebody across the bay. She read it with binoculars.","ask":[["Did she answer?","With a bedsheet out of the window. One word. 'Lunch?'",2],["You could have called.","And then what would I tell you now?",1]]}]}]

const ROOF := [
	{"id":"juno","name":"Juno","job":"Keeper of the roof garden","model":"female","top":"denim_jacket","bottom":"straight_jeans","worn":{},
	"paint":{"top":"7d9a62","bottom":"4b5a6a","hair":"84482c"},"skin":Vector3(1.09,1.03,1.02),"likes":["garden","bench"],"night":["garden","fire"],
	"hello":{"morning":"Water before the sun does. That's the whole secret of a roof.","day":"The bees come up in the lift, I swear. How else?","evening":"The lanterns are on a timer. I still pretend I light them.","night":"Night flowers are open. Lean in, they won't mind."},
	"doing":{"sit":"My knees are full of soil. Sit down, there's room.","dance":"The tomatoes like it when I dance. Yields are up."},
	"friend":"Look, look, a new leaf! I waited so I could show you.","bye":"Don't step on the mint.",
	"talk":[{"title":"The garden","need":0,"say":"Everything here came up in buckets. Eleven tonnes of earth, sixty floors, one very tired lift.","ask":[["Was it worth it?","Smell that. Now ask me again.",2],["Why not use pots?","Pots are apartments. Roots want a neighbourhood.",1]]},
	{"title":"The palms","need":1,"say":"The architect said palms wouldn't survive the wind up here. I read that sentence to them every spring.","ask":[["Spite is good fertiliser.","The best! Dario still can't look at them.",2],["Poor architect.","He brings them water when he thinks I'm not looking.",1]]},
	{"title":"The seed tin","need":2,"say":"My grandmother carried these seeds across two borders in a mint tin. Now they look down on the whole city.","ask":[["She'd love this view.","She'd say the beans are crooked. Then she'd love it.",2],["Keep some safe.","Half of every harvest goes back in the tin. Always.",1]]}]},
	{"id":"marcus","name":"Marcus","job":"Bartender, Halcyon Roof","model":"male","top":"blazer","bottom":"wide_trousers","worn":{},
	"paint":{"top":"26242c","bottom":"3b2a2e"},"skin":Vector3(.72,.60,.54),"likes":["bar","sofa"],"night":["bar"],
	"hello":{"morning":"Coffee only until noon. I'm a professional, not a pirate.","day":"Quiet up here at midday. I polish glasses and win arguments with myself.","evening":"Golden hour. Everyone orders something orange. Watch.","night":"Welcome back to the top. What are we celebrating?"},
	"doing":{"sit":"Checking the sofa. Quality control.","dance":"Shaker practice. The shaker's on the bar, but still."},
	"friend":"Your glass is already cold. I saw the lift light up and guessed.","bye":"The lift's on the left. Gravity does the rest.",
	"talk":[{"title":"Recommendation","need":0,"say":"I don't ask what you want to drink. I ask how your day was. Then I know.","ask":[["Long, but good.","Then something with smoke and honey. To land gently.",2],["Surprise me.","Brave. Beetroot it is. Trust me for exactly one sip.",1]]},
	{"title":"Overheard","need":1,"say":"I've heard nine proposals at this counter. Eight yeses. One 'let me check with my mother'.","ask":[["How did number nine end?","She checked. The mother said yes first.",2],["Isn't it rude to listen?","I'm furniture with a good memory.",1]]},
	{"title":"His own drink","need":2,"say":"I've never named a drink after anyone. A name is a promise, and recipes change.","ask":[["Name one after the view.","The Sixty Floors. It should taste of height... I'm on it.",2],["Name one after Celeste.","Has she said something? She hasn't. You didn't either. Good.",1]]}]},
	{"id":"priya","name":"Priya","job":"Astronomer","model":"female","top":"long_coat","bottom":"","worn":{},
	"paint":{"top":"27325c","bottom":"2b2d3a","hair":"1a1518"},"skin":Vector3(.80,.68,.61),"likes":["view","bench"],"night":["view","pool"],
	"hello":{"morning":"I'm up before the sun to complain that it's coming.","day":"The stars are all still there, you know. They're only being outshouted.","evening":"First one out is usually Venus. She's not a star, but don't tell her.","night":"Clear sky! I could kiss the weather service."},
	"doing":{"sit":"This sofa points almost exactly at Orion. That's why it's mine.","dance":"Everything spins. I'm only joining in."},
	"friend":"Come, come, I kept a constellation warm for you.","bye":"Keep looking. Something always moves.",
	"talk":[{"title":"The sky","need":0,"say":"The light from that one left before this city had a name. And it chose your eye to land in.","ask":[["That makes me feel tiny.","Tiny, but on the guest list. That's how I see it.",2],["Can you really see much here?","Enough. A city sky teaches you to appreciate the loud ones.",1]]},
	{"title":"The lost telescope","need":1,"say":"I had a telescope up here. A gust took the cover, the tripod, and most of my dignity.","ask":[["Did you save the lens?","It's in my kitchen window. My wall has rainbows until ten.",2],["Buy a heavier one.","Juno offered to plant it. In concrete. I'm considering it.",1]]},
	{"title":"The new comet","need":2,"say":"If it's confirmed I get to propose the name. I've been practising my surprised face.","ask":[["What will you call it?","Something short. People should be able to shout it.",2],["Name it after your cat.","Comet Biscuit... no, wait, that's Kofi's scooter. Hm.",1]]}]},
	{"id":"dario","name":"Dario","job":"Architect of the tower","model":"male","top":"long_coat","bottom":"straight_jeans","worn":{"eyes":"sunglasses"},
	"paint":{"top":"6c6f78","bottom":"23252d","hair":"b9b4aa"},"skin":Vector3(1.06,1.0,.98),"likes":["walk","view","pool"],"night":["fire","sofa"],
	"hello":{"morning":"See how the tower's shadow points at the harbour at eight? Intentional.","day":"Harsh light today. Every mistake is visible. I've counted three.","evening":"At this hour even my first building looks good. Over there. The brown one.","night":"Every lit window is somebody who proved me right. Or left a lamp on."},
	"doing":{"sit":"I designed this terrace for standing. Ridiculous. Sitting's much better.","dance":"The floor holds four hundred people. I'm using the margin."},
	"friend":"Finally, someone to be honest with me. What do you think of the railing?","bye":"Mind the gap I didn't draw.",
	"talk":[{"title":"The tower","need":0,"say":"They wanted a restaurant for the rich up here. I drew a garden and pretended I'd misread the brief.","ask":[["Best mistake in the city.","I framed the angry letter. It hangs in the lift machine room.",2],["Did you get fired?","Twice. The second time they'd seen the view.",1]]},
	{"title":"The palms","need":1,"say":"I told Juno the wind would take the palms. I've been wrong in public for six years.","ask":[["You water them, don't you?","Tuesdays. Tell her and I'll deny it in three languages.",2],["Admit it and move on.","I'm an architect. We call it a 'revised assumption'.",1]]},
	{"title":"The next drawing","need":2,"say":"I have one more building in me. Small. A tram stop with a proper bench.","ask":[["That would matter more than a tower.","...Yes. A thousand people a day, five minutes each. Yes.",2],["Only a tram stop?","Only! Where do you think people fall in love?",1]]}]},
	{"id":"celeste","name":"Celeste","job":"Violinist","model":"female","top":"blazer","bottom":"wide_trousers","worn":{},
	"paint":{"top":"c9a6b4","hair":"c2a274","bottom":"2d2530"},"skin":Vector3(1.10,1.05,1.05),"likes":["pool","garden"],"night":["fire","pool"],
	"hello":{"morning":"Scales first, then speech. Ask me in an hour.","day":"The wind hums in the railing. It's a little flat, poor thing.","evening":"I play better when the sky's changing. I have to keep up.","night":"Listen how far the traffic is. It almost sounds like applause."},
	"doing":{"sit":"I'm rehearsing in my head. It's the only quiet hall I know.","dance":"Theo gave me a beat for the slow movement. I may never recover."},
	"friend":"Oh good, it's you! I can stop being elegant.","bye":"Softly now. Exit on the quiet note.",
	"talk":[{"title":"The violin","need":0,"say":"It's older than the country it was made in. I'm only the one carrying it at the moment.","ask":[["Who had it before you?","A ship's doctor. There's salt in the varnish. You can hear it.",2],["Aren't you afraid to drop it?","Every day. It keeps my hands polite.",1]]},
	{"title":"Rooftop concerts","need":1,"say":"I once played up here in the rain for six people and a pigeon. Best audience of my life.","ask":[["I'd have been number seven.","Then I owe you a rainy evening. I'll write it down.",2],["Did the pigeon clap?","It left during the encore. A critic.",1]]},
	{"title":"The duet","need":2,"say":"Someone leaves a drink on the piano every time I play. No note. Always the right one.","ask":[["Ask the man behind the bar.","Marcus? ...Oh. Oh, I've been very slow, haven't I?",2],["Maybe it's the house.","The house doesn't know I like rosemary.",1]]}]},
	{"id":"owen","name":"Owen","job":"Chef of the terrace kitchen","model":"male","top":"hoodie","bottom":"joggers","worn":{"head":"cap"},
	"paint":{"top":"efe9dc","bottom":"4b4a52","hair":"8d4a2c"},"skin":Vector3(1.10,1.03,1.02),"likes":["fire","garden"],"night":["bar","fire","sofa"],
	"hello":{"morning":"Dough's resting. I'm not. That's the wrong way round.","day":"Juno's basil is out of control, so today everything's green.","evening":"Service in ten. I've got time for precisely one joke.","night":"Kitchen's closed. There's soup, though. There's always soup."},
	"doing":{"sit":"First time I've sat down since Tuesday. What day is it?","dance":"Kitchen shuffle. You learn it or you get burned."},
	"friend":"Taste-tester! Don't eat anywhere else first, I'll know.","bye":"Eat something. I mean it.",
	"talk":[{"title":"Tonight's menu","need":0,"say":"Three things, all with fire. A menu with forty dishes is a cry for help.","ask":[["Which one should I have?","The charred leek. Everyone laughs. Then it goes quiet.",2],["I'd just like chips.","Best chips on the skyline. No shame here.",1]]},
	{"title":"The soup","need":1,"say":"The soup pot hasn't been empty in four years. It's less a recipe, more a colleague.","ask":[["Does it have a name?","Margaret. She's better on Fridays.",2],["Is that even allowed?","The inspector asked for seconds. I took it as a yes.",1]]},
	{"title":"Mistakes","need":2,"say":"I burned the wedding cake for Marcus's sister. We served it as 'smoked'. She still asks for it.","ask":[["That's how classics happen.","Every classic is an accident with good manners.",2],["Did you confess?","At the anniversary. She'd known all along.",1]]}]}]

const PLACES := {"downtown":DOWNTOWN, "coast":COAST, "roof":ROOF}
## Who of them can be met in the newer places (world/places.gd) on a day out.
const GUESTS := {
	"village":["priya","lena","rafael","noor","kofi","celeste","elio"],
	"fair":["theo","ines","salome","yuki","andre","mara","juno"],
	"glasshouse":["priya","celeste","noor","elio","salome","rafael","bea"],
	"park":["bea","tomas","juno","marcus","dario","owen","ines"]}


## Everybody who is about in a place.
static func of(place: String) -> Array:
	if PLACES.has(place):
		return PLACES[place]
	return GUESTS.get(place,[]).map(find)
## Friendship points that open the next level, its name and its one-time gift.
const LEVELS := [3, 8, 15]
const TITLES := ["New face", "Familiar face", "Good company", "Close friend"]
const GIFTS := [20, 40, 80]

static func find(id: String) -> Dictionary:
	for place: Array in PLACES.values():
		for person: Dictionary in place:
			if person.id == id:
				return person
	return {}

static func level(points: int) -> int:
	var value := 0
	for need: int in LEVELS:
		value += int(points >= need)
	return value

static func part_of_day(hour: float) -> String:
	if hour >= 5.0 and hour < 11.0:
		return "morning"
	if hour >= 11.0 and hour < 17.0:
		return "day"
	return "evening" if hour >= 17.0 and hour < 21.5 else "night"

## Who they are to look at (actor/person.gd). wears: clothes for these people that
## need the new body, instead of top and bottom above; worn: the same for accessories.
const PEOPLE := {
	"mara":{"face":"f1","skin":3,"eyes":"brown","hair":"waves","tint":"Copper","makeup":"soft","shape":"average","height":0,"tune":[0,0,0,0,0,0],"beard":"","marks":"","ink":"moons","nails":"","wears":{"top":"polo_shirt","bottom":"wide_trousers","shoes":"high_tops"},"worn":{"ears":"hoops"}},
	"theo":{"face":"m3","skin":7,"eyes":"dark","hair":"locs","tint":"Jet","beard":"circle","shape":"slim","height":2,"tune":[0,0,0,0,0,0],"makeup":"","marks":"","ink":"vines","nails":"","wears":{"top":"big_tee","bottom":"baggy_jeans","shoes":"high_tops"},"worn":{"head":"headphones","neck":"bold_chain"}},
	"ines":{"face":"f4","skin":4,"eyes":"brown","hair":"bun","tint":"Jet","makeup":"red","shape":"slim","height":2,"tune":[-1,1,0,-1,0,1],"beard":"","marks":"","ink":"","nails":"Red","wears":{"top":"long_coat","bottom":"tuxedo_trousers","shoes":"ankle_boots"},"worn":{"eyes":"cat_eye","ears":"pearl_studs"}},
	"kofi":{"face":"m7","skin":6,"eyes":"dark","hair":"taper","tint":"Jet","beard":"","shape":"athletic","height":1,"tune":[0,0,0,0,0,0],"makeup":"","marks":"","ink":"","nails":"","wears":{"top":"windbreaker","bottom":"track_trousers","shoes":"runners"},"worn":{"wrist":"sport_watch","back":"backpack"}},
	"lena":{"face":"f5","skin":0,"eyes":"blue","hair":"bob","tint":"Honey","makeup":"","shape":"average","height":-2,"tune":[0,-2,1,1,2,0],"beard":"","marks":"freckles","ink":"","nails":"Sky","wears":{"top":"hoodie","bottom":"denim_skirt","shoes":"high_tops"},"worn":{"back":"backpack"}},
	"rafael":{"face":"m5","skin":3,"eyes":"hazel","hair":"swept","tint":"Silver","beard":"short","shape":"average","height":0,"tune":[0,1,0,0,0,0],"makeup":"","marks":"","ink":"","nails":"","wears":{"top":"chunky_cardigan","bottom":"corduroy_trousers","shoes":"loafers"},"worn":{"head":"beret","eyes":"round_glasses"}},
	"noor":{"face":"f4","skin":4,"eyes":"dark","hair":"long","tint":"Espresso","makeup":"smoky","shape":"curvy","height":0,"tune":[0,0,0,0,0,0],"beard":"","marks":"","ink":"","nails":"Black","wears":{"top":"biker_jacket","bottom":"leather_trousers","shoes":"ankle_boots"},"worn":{"ears":"hoops"}},
	"tomas":{"face":"m2","skin":2,"eyes":"blue","hair":"crop","tint":"Honey","beard":"full","shape":"plus","height":1,"tune":[2,1,-1,1,-1,0],"makeup":"","marks":"","ink":"waves","nails":"","wears":{"top":"polo_shirt","bottom":"chino_shorts","shoes":"loafers"},"worn":{"head":"cap","wrist":"braided_band"}},
	"yuki":{"face":"f3","skin":2,"eyes":"dark","hair":"crop","tint":"Jet","makeup":"","shape":"athletic","height":-1,"tune":[0,0,0,-1,1,0],"beard":"","marks":"","ink":"waves","nails":"","wears":{"top":"sports_top","bottom":"denim_shorts","shoes":""},"worn":{"eyes":"sunglasses","neck":"bead_necklace"}},
	"bea":{"face":"f9","skin":8,"eyes":"dark","hair":"coils","tint":"Espresso","makeup":"nude","shape":"curvy","height":0,"tune":[0,0,0,0,0,0],"beard":"","marks":"","ink":"","nails":"","wears":{"top":"linen_vest","bottom":"linen_trousers","shoes":"ballet_flats"},"worn":{"head":"sun_hat"}},
	"andre":{"face":"m6","skin":7,"eyes":"brown","hair":"","tint":"Jet","beard":"short","shape":"plus","height":2,"tune":[0,0,0,0,0,0],"makeup":"","marks":"","ink":"","nails":"","wears":{"top":"camp_shirt","bottom":"linen_trousers","shoes":"loafers"},"worn":{"wrist":"watch"}},
	"salome":{"face":"f2","skin":6,"eyes":"amber","hair":"braids","tint":"Jet","makeup":"","shape":"athletic","height":3,"tune":[-2,1,-1,1,0,0],"beard":"","marks":"","ink":"bands","nails":"","wears":{"top":"sports_top","bottom":"leggings","shoes":"runners"},"worn":{"wrist":"sport_watch"}},
	"elio":{"face":"m8","skin":4,"eyes":"green","hair":"swept","tint":"Copper","beard":"stubble","shape":"slim","height":1,"tune":[0,0,0,0,0,0],"makeup":"","marks":"","ink":"","nails":"","wears":{"top":"camp_shirt","bottom":"swim_shorts","shoes":""},"worn":{"eyes":"aviators","neck":"bead_necklace"}},
	"juno":{"face":"f7","skin":4,"eyes":"green","hair":"braids","tint":"Copper","makeup":"","shape":"plus","height":-1,"tune":[0,0,0,0,0,0],"beard":"","marks":"sunny","ink":"","nails":"Mint","wears":{"top":"dungarees","bottom":"","shoes":"hiking_boots"},"worn":{"head":"bucket_hat"}},
	"marcus":{"face":"m10","skin":5,"eyes":"brown","hair":"buzz","tint":"Jet","beard":"circle","shape":"athletic","height":2,"tune":[0,0,0,0,0,0],"makeup":"","marks":"","ink":"bands","nails":"","wears":{"top":"waistcoat_shirt","bottom":"tuxedo_trousers","shoes":"loafers"},"worn":{}},
	"priya":{"face":"f6","skin":6,"eyes":"dark","hair":"waves","tint":"Jet","makeup":"berry","shape":"curvy","height":-2,"tune":[0,0,0,0,0,0],"beard":"","marks":"","ink":"","nails":"Gold","wears":{"top":"sun_dress","bottom":"","shoes":"ballet_flats"},"worn":{"ears":"drop_earrings","eyes":"square_glasses"}},
	"dario":{"face":"m1","skin":4,"eyes":"brown","hair":"crop","tint":"Espresso","beard":"full","shape":"average","height":-1,"tune":[2,1,0,1,-1,0],"makeup":"","marks":"","ink":"","nails":"","wears":{"top":"suit_jacket","bottom":"tuxedo_trousers","shoes":"loafers"},"worn":{"eyes":"square_glasses","wrist":"watch"}},
	"celeste":{"face":"f8","skin":1,"eyes":"grey","hair":"bun","tint":"Silver","makeup":"red","shape":"slim","height":3,"tune":[0,0,0,0,0,0],"beard":"","marks":"","ink":"","nails":"","wears":{"top":"evening_gown","bottom":"","shoes":"ballet_flats"},"worn":{"ears":"pearl_studs"}},
	"owen":{"face":"m9","skin":0,"eyes":"green","hair":"curls","tint":"Copper","beard":"","shape":"slim","height":2,"tune":[0,0,0,0,0,0],"makeup":"","marks":"freckles","ink":"sun","nails":"","wears":{"top":"chef_jacket","bottom":"straight_jeans","shoes":"court_sneakers"},"worn":{}}}
