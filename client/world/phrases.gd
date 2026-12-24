extends RefCounted
## What everybody can say: questions of their own, comfort, riddles, small talk.
## {x} is what the player said, {n} their name, {own} the resident's own answer.

## Written the short way -> the long way, so that one pattern is enough.
const SHORT := {"favrite":"favourite","favorit":"favourite","favourit":"favourite","favroite":"favourite","wich":"which","wen":"when","becuase":"because","becouse":"because","freind":"friend","tommorow":"tomorrow","tomorow":"tomorrow","u":"you","r":"are","ur":"your","ure":"youre","ya":"you","y":"why","whats":"what is","wat":"what","wut":"what","wot":"what","wheres":"where is","whos":"who is","hows":"how is","wanna":"want to","gonna":"going to","gotta":"have to","gimme":"give me","lemme":"let me","dunno":"dont know","idk":"i dont know","pls":"please","plz":"please","thx":"thanks","ty":"thanks","bc":"because","cuz":"because","cause":"because","favorite":"favourite","fav":"favourite","fave":"favourite","color":"colour","mom":"mother","mum":"mother","mommy":"mother","dad":"father","daddy":"father","bf":"boyfriend","gf":"girlfriend","bestie":"best friend","tmr":"tomorrow","tmrw":"tomorrow","rn":"right now","wyd":"what are you doing","hbu":"how about you","wbu":"what about you","hru":"how are you","sup":"whats up","ive":"i have","ill":"i will","id":"i would","theres":"there is","thats":"that is","its":"it is","cant":"cannot","tho":"though","kinda":"kind of","sis":"sister","bro":"brother","lmao":"haha","lol":"haha","hahaha":"haha","hehe":"haha","rofl":"haha","omg":"wow","nvm":"never mind","kool":"cool","gn":"good night","gm":"good morning","np":"no problem","srsly":"seriously","bday":"birthday"}

## Greetings in other languages: they know a word or two.
const HELLO := {"hallo":"Hallo! That's most of my German, so be gentle.","guten":"Guten Tag! I practised that one.","hola":"¡Hola! I can also order two coffees. That's where it ends.","ciao":"Ciao! See, I'm practically fluent.","bonjour":"Bonjour! My accent's a crime, I know.","salut":"Salut! Come in, come in.","merhaba":"Merhaba! Somebody at the market taught me that.","pershendetje":"Përshëndetje! Did I say it right? I practised.","tungjatjeta":"Tungjatjeta! That one took me a week.","mire":"Mirë! See, I pay attention.","namaste":"Namaste. Good to have you here.","salam":"Salam! Sit a while.","konnichiwa":"Konnichiwa! Yuki would say I bow too fast.","ola":"Olá! That sounds like summer.","hej":"Hej! Short and friendly, I like it.","privet":"Privet! That's my whole vocabulary, sorry."}

## Their questions. ask; own: which of their own lines answers it; quick: three taps for
## the player; later: how they come back to it another day.
const QUESTIONS := {
	"food":{"ask":["What's your favourite food? This tells me everything.","If you could only eat one thing forever, what would it be?"],"own":"dish","quick":["Pizza","Something sweet","My family's cooking"],"later":["I walked past somebody eating {x} and thought of you.","Had any {x} lately? Now I want some."]},
	"music":{"ask":["What do you listen to when nobody's around?","What's the last song you had on repeat?"],"own":"song","quick":["Something slow","Anything I can dance to","Old songs"],"later":["Somebody was playing {x} earlier. Your sort of thing, right?"]},
	"colour":{"ask":["What's your colour? Not the one you wear. The one you mean."],"own":"colour","quick":["Black","Blue","Something loud"],"later":["I saw something in {x} today. It had your name on it. Not really, but nearly."]},
	"season":{"ask":["Which season do you belong to?"],"own":"season","quick":["Summer","Autumn","Winter"],"later":["You're a {x} person. I haven't forgotten."]},
	"hometown":{"ask":["Where did you grow up?","What was it like where you come from?"],"own":"from","quick":["In a small town","In a big city","All over the place"],"later":["Tell me more about where you grew up one day. {x}, wasn't it?"]},
	"hobby":{"ask":["What do you do with a free afternoon?","What can you do for hours without noticing the time?"],"own":"habit","quick":["Playing games","Listening to music","Absolutely nothing"],"later":["Did you get any time for {x} this week?"]},
	"dream":{"ask":["If one thing could come true tomorrow, what would you pick?","What are you dreaming of? The big one, not last night."],"own":"dream","quick":["Seeing the world","A home of my own","Making something great"],"later":["I've been thinking about your dream. {x}. Don't let go of it."]},
	"hours":{"ask":["Are you a morning person or a night person?"],"own":"morning","quick":["Morning","Night, always","Neither"],"later":["{x}, you said. I can sort of see it on you."]},
	"animal":{"ask":["If you were an animal, which one? Quick, don't think."],"own":"*animals","quick":["A cat","A wolf","Something that sleeps all day"],"later":["I still think {x} was the right animal for you."]},
	"laugh":{"ask":["What made you laugh lately?"],"own":"laugh","quick":["A stupid video","A friend","Honestly, nothing"],"later":[]},
	"childhood":{"ask":["What were you like as a child?"],"own":"child","quick":["Quiet","A little chaos","Always outside"],"later":["I tried to imagine you as a child. {x}. It works."]},
	"proud":{"ask":["What are you proud of? Small things count.","What did you do well this week?"],"own":"proud","quick":["I kept going","I helped someone","I can't think of anything"],"later":["You told me you were proud of something. {x}. You still should be."]},
	"place":{"ask":["Where do you like it best in this city?"],"own":"spot","quick":["At the beach","On the roof at night","Wherever there's music"],"later":["I went where you like it best. {x}. You've got taste."]},
	"friend":{"ask":["Who do you call first when something good happens?"],"own":"*friendship","quick":["My best friend","My family","Nobody, really"],"later":["Have you called the person you call first? {x}. Do it today."]},
	"wish":{"ask":["What would you do with a whole day and no phone?"],"own":"spot","quick":["Sleep","Go outside","Panic a little"],"later":[]},
	"power":{"ask":["One superpower, but it only works on Tuesdays. Which one?"],"own":"laugh","quick":["Flying","Being invisible","Stopping time"],"later":["It's not even Tuesday and I'm thinking about your superpower. {x}!"]},
	"afraid":{"ask":["Is there something you're a little afraid of? You don't have to say."],"own":"fear","quick":["The dark","Being alone","Spiders, obviously"],"later":[],"level":1},
	"change":{"ask":["If you could change one thing about yourself overnight, would you?"],"own":"regret","quick":["No, I'm fine","I'd worry less","I'd be braver"],"later":[],"level":1}}
const ANSWERED := ["{x}. Good answer. With me it's like this: {own}","{x}! I should have guessed. Me? {own}","{x}, hm? That tells me more than you think. {own}","I like that. {x}. My turn, then: {own}","{x}. I'm writing that down in my head. {own}"]
const NO_ANSWER := ["That's all right, you don't have to know. {own}","Then I'll go first: {own}","No answer is an answer, too. For what it's worth: {own}"]

const FACTS := { # what the player asks -> which of their lines answers
	"from":["where are you from","where do you come from","where did you grow up","where were you born","your hometown","you born","come from"],
	"family":["your family","your parents","any brothers","any sisters","siblings","your mother","your father","your sister","your brother","any kids","any children","have kids","have children","are you married"],
	"home":["where do you live","your home","your flat","your house","your apartment","your place","live alone"],
	"child":["as a child","as a kid","when you were little","when you were young","when you were a kid","when you were a child","your childhood","were you like"],
	"dream":["your dream","your dreams","do you dream","your goal","your goals","your wish","wish for","want in life","want to be"],
	"fear":["afraid of","your fear","your fears","scares you","scare you","scared of","your nightmare"],
	"secret":["a secret","your secret","any secrets","secrets","nobody knows"],
	"regret":["regret","regrets","your mistake","biggest mistake","do differently"],
	"proud":["proud","achievement","achieved","best thing you"],
	"habit":["habit","habits","weird about you","strange about you","quirk","your hobby","your hobbies","free time","for fun"],
	"dish":["favourite food","favourite dish","favourite meal","like to eat","you eat","you hungry"],
	"drink":["favourite drink","like to drink","you drink","tea or coffee","coffee or tea"],
	"song":["favourite song","favourite music","favourite band","listen to","kind of music","what music"],
	"colour":["favourite colour","your colour","what colour"],
	"spot":["favourite place","favourite spot","best place","best spot","hang out"],
	"book":["favourite book","do you read","you reading","favourite film","favourite movie","good book"],
	"season":["favourite season","favourite time of year","which season","summer or winter","winter or summer"],
	"morning":["morning person","get up","wake up","night person","night owl"],
	"advice":["advice","your wisdom","wise words","something wise","life lesson","motto","inspire me","motivate me"],
	"laugh":["funny story","funniest","made you laugh","something funny","weirdest thing","strangest thing","craziest"]}
## Where a talk goes from there when somebody says "tell me more".
const ON := {"from":"child","child":"family","family":"home","home":"habit","habit":"laugh","dream":"fear","fear":"advice","secret":"regret","regret":"advice","proud":"dream","dish":"drink","drink":"laugh","song":"*music","colour":"season","spot":"*city","book":"laugh","season":"morning","morning":"habit","advice":"proud","laugh":"child","news":"habit"}
const NEED := {"fear":1,"regret":1,"secret":2} # friendship before they tell

const NOT_YET := {"fear":["That's a third-coffee question. Ask me again when we know each other better.","Everybody's got one. I'll tell you mine another day."],
	"regret":["There's one. I don't hand it out on the first day.","I'd need to know you a bit better for that."],
	"secret":["Ha! No. Earn it first.","My secrets have a waiting list. You're on it, though.","Come by more often. Secrets need a bit of trust to stand on."]}
const WHY := ["Hard to say. It goes a long way back.","I've asked myself that.","Good question. I think it's just how I'm built.","Because somebody has to. No, really, I don't know."]
const MORE := ["There isn't much more to it. But since you're asking:","All right, since you're still here.","You really want to know?","Well."]

## Something hard happened: what it is about -> what they say.
const HARD := {
	"loss":[["died","dead","death","funeral","passed away","lost my","grave"],["I'm so sorry. There's nothing clever to say, so I won't try. What were they like?","I'm sorry. You don't have to be all right today. I'm here if you want to tell me about them."]],
	"cruel":[["bullied","bully","bullying","make fun of me","laugh at me","mean to me","hate me","hates me","called me","insulted"],["That says something about them and nothing about you. Is there somebody near you who knows about it?","Nobody gets to treat you like that. Please tell someone you trust, it gets smaller when it's shared."]],
	"heart":[["broke up","breakup","broken heart","heartbroken","left me","dumped","cheated","miss him","miss her","miss them","my ex"],["Oh no. That hurts in places you didn't know you had. Do you miss them, or are you angry?","I'm sorry. You're allowed to be a mess about it. Eat something, and don't write to them tonight."]],
	"family":[["my parents","my mother","my father","my sister","my brother","at home","my family","argument","fight","fighting","shouting","yelled"],["Family knows exactly where the sore spots are. They put them there. Did you get to say your side?","That's hard, because you can't just walk away from it. Does it happen often, or was it a bad day?"]],
	"school":[["exam","exams","test","school","grades","grade","homework","study","studying","failed","fail","teacher","university"],["One bad mark is one bad day, not a verdict on you. What went wrong, do you think?","You're more than what fits on a test. Take one small piece of it tomorrow. Which one's the smallest?"]],
	"work":[["work","job","boss","fired","office","shift","colleague","colleagues","customers"],["Work takes a bite out of everybody some days. Is it the work, or the people?","You gave them your day. Don't give them your evening as well. What would do you good now?"]],
	"money":[["money","rent","debt","bills","broke","afford"],["Money worries are the loudest kind at night. Write it down on paper once, it gets quieter. Is there someone who can look at it with you?"]],
	"friend":[["my friend","friends","best friend","ignored","left out","nobody","no one","alone"],["Being left out stings at every age. I'm glad you're here. Is there one person you could write to today?","That's a lonely feeling. For what it's worth, I noticed when you came in."]],
	"health":[["sick","ill","pain","hurts","hospital","doctor","headache","fever"],["Then you should be lying down and not standing around with me. Has somebody had a look at it?","I hope it passes soon. If it doesn't, let someone who knows about it take a look, promise?"]],
	"sleep":[["sleep","tired","exhausted","awake","insomnia","nightmare"],["No sleep makes everything twice as big. Maybe tonight, one hour earlier, with the phone in another room?","Then don't decide anything today. Tired people are too hard on themselves."]]}
const SOFT := ["Thank you for telling me. You don't have to carry that around alone.","I hear you. No hurry, take your time.","That makes sense, you know. Anyone would feel that.","I'd have felt the same. What would help a little, right now?","I'm on your side, for what it's worth."]

## Something is coming up: they wish luck, and ask how it went.
const PLANS := {
	"exam":[["exam","test","exams","presentation"],"Good luck! Sleep before it, that's half the mark. I'll ask you how it went.","So? How did the exam go?"],
	"interview":[["interview"],"Oh, exciting! They'd be lucky to have you. Tell me afterwards.","How was the interview? I kept thinking about it."],
	"date":[["date"],"A date! Be yourself. If that doesn't work, it wasn't the right person. I want to hear everything.","And? How was the date?"],
	"trip":[["trip","flight","holiday","holidays","vacation","travelling","traveling","journey"],"How lovely. Bring back a story, not a magnet.","You're back! How was the trip?"],
	"party":[["party","concert","festival","wedding"],"Oh, dance once for me. I'll ask about it.","How was the party? Did you dance?"],
	"match":[["match","tournament","competition","race"],"Then go and show them. I'm on your side, whoever the others are.","How did the match go?"],
	"birthday":[["birthday"],"Your birthday! I'm going to remember that.","How was your birthday? Was there cake?"],
	"doctor":[["doctor","dentist","hospital","appointment"],"I'll keep my fingers crossed that it's quick and boring. Tell me how it was.","How did your appointment go?"]}
const WENT := {"good":["I knew it! No, I didn't, but I hoped. That's wonderful.","Yes! That deserves a dance. Or at least a biscuit."],
	"bad":["Oh. I'm sorry. It counts that you went.","Then it was a practice run. The next one doesn't know about this one."],
	"so":["Somewhere in the middle, then. Most things are. I'm glad it's behind you.","Well, you did it. That's more than thinking about it."]}

## "I went to…", "I bought…": what somebody says who is really listening.
const DID := {
	"went to":["{x}? Was it good, or good for a story?","You went to {x}! What was the best bit?"],
	"watched":["{x}? Would you watch it again?","Was {x} any good? No spoilers. Well, small ones."],
	"played":["{x}? Did you win?","And, how was {x}?"],
	"ate":["{x}! And you didn't bring me any?","Now I want {x}. Thanks for that."],
	"bought":["{x}? Show me! Do you love it, or do you only like it?","A good buy, or a bad day?"],
	"made":["You made {x} yourself? I'm impressed. How long did it take?","{x}! People who make things are my favourite people."],
	"met":["You met {x}? What are they like?","And? Will you see {x} again?"],
	"saw":["{x}? Where? I miss everything.","You saw {x}? Tell me properly."],
	"won":["You won! I'm proud, and I had nothing to do with it.","{x}? Congratulations! Did anyone cheer?"],
	"lost":["Oh no, {x}? Where did you see it last?","Losing {x} is no fun. Is there a chance it turns up?"],
	"finished":["You finished {x}! Did you celebrate? You should celebrate.","{x}, done! How does it feel?"],
	"learned":["{x}? Teach me one thing about it.","Good for you. What was the hardest part of {x}?"],
	"dreamt":["{x}? In colour? Dreams always stop at the best part.","Dreams are strange. What do you think it meant?"]}
const NEED_TO := ["You'll manage. Start with the piece that takes five minutes.","Do you want to, or do you only have to?","Then go. No, wait, stay two more minutes. Then go."]
const WANT_TO := ["What's stopping you?","Then do it before you talk yourself out of it.","I like that. What would be the first step?","Good. Say it out loud once more, it's getting more real."]
const THINK := ["What makes you say that?","Could be. I'd have to sleep on it.","You might be right, and I don't say that often.","I see it a bit differently, but tell me why."]
const ABOUT_ME := ["Am I? Nobody's told me that before.","You think so? I'll look in the mirror later.","I'll take that as a compliment, whatever it was."]
const BACK := {"yes":["Good. I like a clear yes.","I thought so.","Right?"],"no":["Fair enough.","Honest. Good.","No? All right, no."],
	"wow":["I know!","Right?","That's what I said."],"ok":["Mm.","So.","Anyway."],"haha":["There it is. That laugh.","I'm funnier than I look.","I'll use that one again."],"maybe":["Maybe is a good place to start.","A careful answer. I respect that."],"idk":["Me neither, if that helps.","Not knowing is underrated."]}
const LEAD := ["By the way.","Something else.","That reminds me.","Did I tell you?","Oh, and."]

const RIDDLES := [["What gets wetter the more it dries?",["towel"],"You use it after a swim.","A towel."],["I have a neck but no head. What am I?",["bottle"],"Andre has a shelf full of them.","A bottle."],["What has keys but can't open a door?",["piano","keyboard"],"Celeste stands next to one sometimes.","A piano."],["The more you take, the more you leave behind. What are they?",["steps","footsteps","step"],"You make them on the beach.","Footsteps."],["What goes up and never comes down?",["age"],"You've got one. It changes once a year.","Your age."],["What can travel round the world and stay in a corner?",["stamp"],"It's on a letter.","A stamp."],["What has hands but can't clap?",["clock","watch"],"It hangs on a wall.","A clock."],["What's full of holes and still holds water?",["sponge"],"There's one in every kitchen.","A sponge."]]
const EITHER := ["Would you rather fly but only one metre high, or be invisible but only when nobody's looking?","Would you rather always be ten minutes late or an hour early?","Would you rather talk to animals or speak every language?","Would you rather live by the sea or above the clouds?","Would you rather never be cold again or never be tired again?","Would you rather know how it ends or when it ends?","Would you rather give up music or sweets?"]
const JOKES := ["I told the tram a joke once. It didn't stop.","Why did the lamp post apply for a day job? It was tired of the night shift.","I tried to write a book about standing still. It's going nowhere.","My umbrella and I broke up. It couldn't handle the pressure.","A pigeon asked me for directions. I said: you've got wings, figure it out.","I bought a clock with no hands. It's timeless.","The lift and I had an argument. It took things to another level.","I told my plants a secret. Now it's all over the garden.","I used to be afraid of stairs. I took steps.","A ghost walked into the café. We don't serve spirits before six."]

## Things about the game itself: only what is true.
const GUIDE := [
	[["earn","credits","make money","get money","need money"],"Work! The pins on the map show you who needs somebody: serve at the café, ride deliveries, or play a Night Shift at the club. And people who like you give you something now and then."],
	[["buy clothes","new clothes","where can i shop","shop","shopping"],"Luma's the place for clothes. Ines will look at your shoes first, don't take it personally."],
	[["change my look","change my clothes","change my face","how do i look different","new look"],"Open your wardrobe. Pick somebody you like, then an outfit, and every colour from hair to shoes is yours to change."],
	[["furniture","decorate","my room","new home","buy a house","buy a home"],"Go home and move things around until it feels like you. There are bigger homes to buy as well, once you've saved up."],
	[["take a photo","take a picture","photo","selfie"],"Use the camera button. The light's best just before sunset, ask Rafael."],
	[["beach","the coast","the sea","swim","surf"],"The coast is a map away. Yuki teaches, Tomas sails, and Andre makes sure nobody goes thirsty."],
	[["the roof","halcyon","rooftop"],"Halcyon Roof! Go at night. There's a pool, a garden and a bar, and Priya will explain the sky to you whether you ask or not."],
	[["the club","after dark club","go dancing","party tonight"],"After Dark. It gets good when the sun's gone. Theo never plays the same night twice."],
	[["snow","village","tannfell","skate","skating","mountains"],"Tannfell! A village up in the snow. Skate on Mirror Lake, warm up at the springs, and be on Countdown Square at New Year."],
	[["funfair","fair","merrylight","big wheel","carousel","rides"],"Merrylight Quay. Ride the big wheel at night, you see every light in the city. And hold on to your popcorn."],
	[["park","alderwater","picnic","rowing"],"Alderwater Park. Row a boat, have a picnic, or make a fool of yourself in the training yard."],
	[["glasshouse","moonfern","glowing plants"],"Moonfern House. Everything in there glows after dark. Go with somebody you like."],
	[["where can i go","new places","what places","travel to"],"Beach, roof, park, funfair, the snow village and the glasshouse. The map takes you anywhere."],
	[["fishing","fish","where can i fish"],"Any water will do. Early or late is best, and there are fish that only one place has."],
	[["what games","which games","minigames","mini games"],"Sparring, dance battles, arm wrestling, racing, fishing, four in a row... Tap Games. Or challenge me."],
	[["a pet","get a cat","get a dog","adopt"],"You can adopt one at home. Cat, dog, rabbit, ferret, even a tortoise. They come along when you go out."],
	[["throw a party","house party","party at home"],"Invite people home! Put some food out, turn the music up, and leave room to dance. They'll write in your guest book."],
	[["find love","get a girlfriend","get a boyfriend","how do i date"],"Talk to somebody, listen, bring them something they love. Then ask. The worst they can say is no, and they stay your friend."],
	[["play with friends","multiplayer","other players","online"],"There's a Social button for that. It needs a server that somebody you trust is running."],
	[["level up","my level","next level"],"Do a bit of everything: jobs, talks, dances. Your level grows by itself while you're busy living."]]

const SUBJECTS := {
	"sea":[["sea","ocean","water","waves","beach","swim","swimming","boat","fish"],["The sea's the only thing that's never bored of us.","I go and look at it when my head's too full. It's got room."]],
	"night":[["night","nights","midnight","stars","moon","dark"],["Things get quieter at night, and people get more honest.","I like the hour when the last tram's gone and nobody's in a hurry."]],
	"friendship":[["friend","friends","friendship"],["You need about three good ones. I'm still counting mine.","Friends are the people you can be boring with."]],
	"family":[["family","parents","mother","father","sister","brother","grandmother","grandma","grandfather"],["Family's a long story with the same six people in it.","You can choose your friends and your furniture. Not that."]],
	"travel":[["travel","travelling","trip","holiday","country","world","plane","train"],["I'd like to see more of it. But I'd want to be home for breakfast.","The best part of a trip's the moment you're lost and don't mind."]],
	"art":[["art","painting","drawing","draw","paint","museum","picture"],["I don't always understand it, but I always look twice.","Ask Rafael. Then bring a chair, it takes a while."]],
	"school":[["school","study","studying","exam","exams","university","learn","learning","teacher"],["I liked the breaks. And one teacher. That's all it takes.","You learn the most from things nobody marks."]],
	"phones":[["phone","phones","internet","online","app","apps","video","videos","social media"],["Mine's at the bottom of my bag. It's happier there.","I like it for the maps. The rest makes me tired."]],
	"sport":[["sport","sports","football","volleyball","running","gym","training","match","team"],["I'm a very good spectator. Loud, loyal, badly informed.","I run when I'm late. Does that count?"]],
	"luck":[["luck","lucky","ghost","ghosts","magic","fate","destiny","horoscope"],["I don't believe in it. I just don't provoke it.","I think luck's what you call it when you were paying attention."]],
	"winter":[["winter","snow","christmas","holidays","new year","cold","ice"],["I like the first cold evening, when every window looks warm.","At New Year I make one wish and tell nobody. That's the rule."]],
	"happiness":[["happy","happiness","joy","life","meaning"],["I think it's small and it comes in through the side door.","It's a good day if you laughed once and ate something warm."]],
	"science":[["science","space","planet","planets","physics","maths","math","robot","robots","computer"],["I understand about a third of it, and that third's amazing.","Priya explained it to me once. I nodded for an hour."]],
	"films":[["film","films","movie","movies","cinema","series","show","actor"],["I cry at the wrong moments. Don't sit next to me.","I like it when nothing happens for two hours, but beautifully."]],
	"books":[["book","books","read","reading","novel","story","stories","poem"],["I start five and finish one. The other four are waiting politely.","A good book makes you miss your stop."]]}

## Residents asking each other.
const ASK := {"child":["What were you like as a child?","I bet you were a terrible child."],"dream":["If you could have one thing, what would it be?","What do you still want to do one day?"],"habit":["Why do people say you're strange?","Is there something odd about you I should know?"],"laugh":["Tell me something funny, it's been a day.","What's the strangest thing that's happened to you?"],"proud":["What are you actually proud of?"],"family":["How's your family?","Do you ever talk about your family?"],"dish":["What are you eating tonight?","If I cook for you, what do you want?"],"song":["What's in your head today? You're humming."],"spot":["Where do you go when you want to be left alone?"],"season":["Do you like this time of year?"],"advice":["Give me some advice. Any advice.","What would you tell somebody who's stuck?"],"from":["You've never told me where you're from."],"book":["Are you reading anything?"],"regret":["Is there something you'd do differently?"],"fear":["Is there anything you're scared of?"]}
const HEARD := ["Ha! That explains a lot.","I didn't know that. I'm glad you told me.","You're a strange one. I mean that well.","That's rather lovely, actually.","See, that's why I like talking to you.","Really? You?"]
const COLD := ["Is that so.","Right. Good for you.","I'd have guessed something else."]
const AGREE := ["That's exactly it.","I wish I'd said that.","You and me both."]
const DIFFER := ["I see it differently.","No, no. Listen.","I'll have to disagree with you there."]
const CHIME := ["Are you two still on about that?","I heard that.","Don't believe a word of it.","May I say something? No? Fine.","You two should have a show.","I agree with whoever spoke last.","This is why I walk past slowly."]
const CLOSE := ["Same time tomorrow?","We should do this more often.","I should go. I won't, but I should.","Come by later, I'll be around.","Don't tell anyone I said that.","Now I'm hungry."]

## How they begin when nobody asked: without it a bare answer would hang in the air.
const INTRO := {"from":["I'm not from right here, or maybe I am.","Where I come from?"],"family":["My family, that's a chapter of its own."],"home":["You should see how I live."],"child":["When I was small?","As a child I was no better."],"dream":["You know what I dream of?","If I had one wish?"],"fear":["You know what scares me?"],"secret":["All right. But this stays between us."],"regret":["There's one thing I'd do differently."],"proud":["You know what I'm a bit proud of?"],"habit":["I've got a strange habit."],"dish":["If I could only eat one thing?"],"drink":["What I drink when nobody's looking?"],"song":["The sound I like best?"],"colour":["My colour, if you ever need to know?"],"spot":["My favourite spot?"],"book":["What I read?"],"season":["My time of year?"],"morning":["Me in the morning?"],"advice":["Here's some free advice."],"laugh":["Here's a good one."]}
const VIEW := ["You know what I think about {x}?","If you ask me about {x}:","I've been thinking about {x}."]
const NAMES := {"sport":"sports","phones":"phones","luck":"luck","sleep":"sleep","art":"art"}
## Everyday words, so that nobody "corrects" them into something else.
const COMMON := "peace truce present presents gift gifts rematch challenge favour favours favor date dates dating couple partner girlfriend boyfriend marry fight fighting compete wrestle youre dont didnt doesnt isnt arent cannot wont couldnt shouldnt wouldnt hasnt havent werent theyre lets hes shes weve youve able about above across after again against ago agree all almost alone along already also always among another answer any anyone anything around arrive asked asking away back badly became because become been before began begin behind being believe below best better between beyond both bought bread bring broke broken brought build building built busy buying called calling came care carry catch cause certain chance change cheap check child children choose clean clear close closed cold coming common company corner correct cost count course cover crazy cried crying daily danger days dead deal dear decide deep different difficult dinner dirty door doubt down drawn dress drive drop during each early earth easy eating eight either else empty ending enjoy enough entire equal even ever every exact except expect extra face fact fair fall false family fast fault feel feels fell felt few fight fill final find finish first five floor flying follow foot forever forget forgot form forward found four free fresh friend from front full funny gave getting girl give given giving glad gone grew group grow guess half hand happen happened hard hardly hate have having head hear heard held help here high hold hope horse hour hours house huge human hundred hurry idea important inside instead into join just keep kept kind kitchen knew know known large last late later laugh lead least leave left less lesson letter life light likely line list listen little live lived lives living long longer look looked looking lose lost loud loved lovely lower lucky made mail main make making many mark matter maybe mean meant meet middle might mind mine minute miss missed mistake moment month more most move moved much must name near nearly need needed nice nine nobody none normal note notice number offer often once only open order other others ours outside over pain paper part party pass past perhaps phone piece place plain plan planning plant please plenty point possible power pretty price problem promise proud pull push quick quiet quite rather reach read ready real reason remember rest return rich ride right ring road room round rule running safe said same save saying says scene seat second seem seen self sell send sense sent serious seven several shall shape share sharp short show shut sick side sign silly simple since sing single sister sitting size skin slow small smart smell smile soft sold some somebody someone sometimes somewhere soon sort sound space speak special spend spoke stand start state stay step still stood stop store strange street strong stuff such suddenly sure surprise sweet table take taken taking talk talked talking taste teach team tell telling than thank that their them then there these they thin thing think thinks third this those though thought thousand three through throw time times tiny together told tomorrow tonight took touch toward town train tree tried trip trouble true trust truth trying turn twelve twenty twice type under understand until upon used useful using usual very visit voice wait waiting wake walk walked walking wall want wanted warm wash wasnt watch water wear week weekend went were west what wheel when where which while white whole whose wide wife will wind window wish with within without woman women wonder word words work worked worse worst worth would write writing wrong wrote yard year years yellow yesterday young yours planes trains shoes boots shirt plays played player playing beers bears peach reach teach leach purple green black brown orange"
