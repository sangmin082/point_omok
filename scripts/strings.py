#!/usr/bin/env python3
"""화면 문구의 영어 번역표. 실행하면 PointOmok/Localizable.xcstrings와 InfoPlist.xcstrings를 다시 쓴다.

    python3 scripts/strings.py          # 다시 쓰기
    python3 scripts/strings.py --check  # 코드에 있는데 표에 없는 문구 찾기
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / "PointOmok"

STRINGS = {
    # 홈
    "입찰 오목": "Bid Gomoku",
    "돌을 두지 않습니다. 칸에 값을 매깁니다": "You don't place stones. You price the board.",
    "규칙 보기": "Rules",
    "다섯 줄로 끝나는 규칙": "Five short rules",
    "컴퓨터 대전": "Vs Computer",
    "판마다 선을 번갈아 한 판씩": "The first pick alternates each game",
    "함께 하기": "Pass & Play",
    "한 기기를 주고받으며 몰래 입찰": "Share one device, bid in secret",
    "19×19 · 라운드마다 10포인트 · 남은 포인트는 절반만 이월":
        "19×19 · 10 points a round · half of what's left carries over",
    "쉬움": "Easy",
    "보통": "Normal",
    "어려움": "Hard",
    "%lld승 %lld패 %lld무": "%lldW %lldL %lldD",
    # 게임 화면
    "나가기": "Leave",
    "규칙": "Rules",
    "라운드 %lld": "Round %lld",
    "나": "You",
    "컴퓨터": "Computer",
    "흑": "Black",
    "백": "White",
    "선": "PICKS",
    "%lld 포인트": "%lld points",
    "오목판": "Board",
    "돌 %lld개": "%lld stones",
    "내가 선입니다. 빈칸 세 개를 한 줄로 고르세요": "Your pick. Choose three empty points in a row",
    "흑이 선입니다. 빈칸 세 개를 한 줄로 고르세요": "Black picks. Choose three empty points in a row",
    "백이 선입니다. 빈칸 세 개를 한 줄로 고르세요": "White picks. Choose three empty points in a row",
    "컴퓨터가 세 칸을 고르는 중…": "The computer is picking three points…",
    "A · B · C 칸에 포인트를 나눠 거세요": "Split your points across A · B · C",
    "흑 차례: 상대가 보지 않게 포인트를 거세요": "Black: bid without letting your opponent see",
    "백 차례: 상대가 보지 않게 포인트를 거세요": "White: bid without letting your opponent see",
    "입찰을 숨겼습니다": "Bid hidden",
    "컴퓨터가 고민하는 중…": "The computer is thinking…",
    "입찰 공개": "Bids revealed",
    "무승부": "Draw",
    "승리! 오목을 완성했습니다": "You win! Five in a row",
    "패배… 컴퓨터가 오목을 완성했습니다": "You lose… the computer made five in a row",
    "흑 승리!": "Black wins!",
    "백 승리!": "White wins!",
    "가로 · 세로 · 대각선으로 이어진 세 칸. 양 끝 두 칸을 누르면 가운데가 채워집니다.":
        "Three adjacent points: across, down or diagonal. Tap both ends and the middle fills in.",
    "이 세 칸으로 정하기": "Use these three",
    "흑에게 기기를 넘겨주세요": "Pass the device to Black",
    "백에게 기기를 넘겨주세요": "Pass the device to White",
    "흑 입찰 시작": "Start Black's bid",
    "백 입찰 시작": "Start White's bid",
    "전부": "All in",
    "남는 %lld포인트 중 %lld포인트가 다음 라운드로 넘어갑니다": "%lld left over — %lld carry to the next round",
    "입찰하기": "Place bid",
    "흑 입찰 확정": "Lock in Black's bid",
    "백 입찰 확정": "Lock in White's bid",
    "칸": "Point",
    "같은 포인트를 건 칸은 고르지 않은 쪽의 돌이 놓입니다": "Tied bids go to the player who didn't pick",
    "홈으로": "Home",
    "한 판 더": "Play again",
    "다음 라운드": "Next round",
    # 온라인
    "온라인 대전": "Online",
    "방코드로 친구와 대결": "Play a friend with a room code",
    "상대": "Opponent",
    "상대가 세 칸을 고르는 중…": "Your opponent is picking three points…",
    "상대의 입찰을 기다리는 중…": "Waiting for your opponent's bid…",
    "패배… 상대가 오목을 완성했습니다": "You lose… your opponent made five in a row",
    "상대가 나가서 대국이 끝났습니다": "Your opponent left. The game is over",
    "상대의 입찰이 봉인과 달라 대국을 끝냈습니다": "Your opponent's bid didn't match its seal. The game was ended",
    "연결 중…": "Connecting…",
    "서버가 잠들어 있으면 깨우는 데 최대 1분 정도 걸릴 수 있어요.": "If the server is asleep, waking it can take up to a minute.",
    "매칭 완료": "Matched",
    "대국을 시작합니다.": "Starting the game.",
    "친구와 한 판": "Play a friend",
    "방을 만들어 코드를 공유하거나, 받은 코드로 입장하세요. 첫 선은 무작위로 정해지고, 한 판 더 하면 첫 선이 바뀝니다.":
        "Create a room and share the code, or join with one. Who picks first is random, and it swaps on a rematch.",
    "방 만들기": "Create room",
    "방코드로 입장": "Join with a code",
    "입장": "Join",
    "방이 열렸습니다": "Room is open",
    "친구에게 이 코드를 보내주세요. 입장하는 즉시 대국이 시작됩니다.": "Send this code to a friend. The game starts as soon as they join.",
    "입찰 오목에서 한 판 하자! 방코드: %@": "Play me at Bid Gomoku! Room code: %@",
    "코드 공유하기": "Share code",
    "상대를 기다리는 중…": "Waiting for an opponent…",
    "취소": "Cancel",
    "서버에 연결할 수 없습니다. 잠시 후 다시 시도해 주세요.": "Can't reach the server. Please try again shortly.",
    "서버와 연결이 끊어졌습니다.": "Lost the connection to the server.",
    "존재하지 않는 방 코드입니다.": "That room code doesn't exist.",
    "방이 가득 찼습니다.": "That room is full.",
    "알 수 없는 오류가 발생했습니다.": "Something went wrong.",
    # 규칙
    "닫기": "Close",
    "19×19 판에서 돌을 두는 대신, 칸마다 포인트를 걸어 돌을 따냅니다.":
        "On a 19×19 board you don't place stones — you bid points to win each one.",
    "세 칸 고르기": "Pick three points",
    "선 플레이어가 빈칸 세 개를 고릅니다. 세 칸은 가로·세로·대각선 중 하나로 붙어 있어야 합니다. 선은 라운드마다 바뀝니다.":
        "The picker chooses three empty points that touch in a line: across, down or diagonal. The picker changes every round.",
    "몰래 포인트 걸기": "Bid in secret",
    "두 사람이 동시에, 서로 모르게 세 칸 각각에 포인트를 겁니다. 한 칸에 몰아도 되고 0을 걸어도 됩니다.":
        "Both players secretly bid points on each of the three. Stack everything on one, or bid 0.",
    "돌 놓기": "Stones go down",
    "칸마다 더 많이 건 사람의 돌이 놓입니다. 같은 포인트면 칸을 고르지 않은 사람의 돌이 놓입니다.":
        "Each point gets the stone of the higher bidder. A tie goes to the player who didn't pick.",
    "포인트": "Points",
    "라운드마다 10포인트를 받습니다. 쓰고 남은 포인트는 절반만(소수점 버림) 다음 라운드로 넘어갑니다.":
        "You get 10 points every round. Only half of what you didn't spend (rounded down) carries over.",
    "승리": "Winning",
    "자기 돌 다섯 개를 먼저 한 줄로 이으면 이깁니다. 같은 라운드에 둘 다 오목을 만들면 더 많은 줄을 만든 쪽이 이기고, 줄 수도 같으면 무승부입니다.":
        "First to line up five stones wins. If both make five in the same round, whoever made more lines wins; equal lines is a draw.",
    "요령": "Tips",
    "선은 동점에서 집니다. 꼭 가져야 할 칸에는 상대가 가진 포인트보다 1점 더 걸어야 확실합니다.":
        "The picker loses ties. To be sure of a point, bid one more than everything your opponent has.",
    "아끼면 최대 19포인트까지 모을 수 있습니다. 상대보다 포인트가 많은 선은 원하는 칸 하나를 반드시 가져갑니다.":
        "Saving can build you up to 19 points. A picker with more points than the opponent can always take one point of their choice.",
    "상대가 네 개를 이어 두었다면, 내가 선일 때 그 옆 칸이 든 세 칸은 고르지 않는 편이 안전합니다.":
        "If your opponent has four in a row, don't pick a group that includes the finishing point.",
}


# 문구에 끼워 넣는 변수 중 문자열인 것
STRING_VARIABLES = {"code"}


def catalog(entries):
    strings = {}
    for ko in sorted(entries):
        strings[ko] = {"localizations": {
            "en": {"stringUnit": {"state": "translated", "value": entries[ko]}},
            "ko": {"stringUnit": {"state": "translated", "value": ko if ko != "CFBundleDisplayName" else "입찰 오목"}},
        }}
    return json.dumps({"sourceLanguage": "ko", "strings": strings, "version": "1.0"},
                      ensure_ascii=False, indent=2) + "\n"


def used_keys():
    keys = set()
    for path in (APP / "Views").glob("*.swift"):
        for line in path.read_text().splitlines():
            code = line.split("//")[0]
            for literal in re.findall(r'"((?:[^"\\]|\\.)*)"', code):
                if not re.search(r"[가-힣]", literal):
                    continue
                key, depth, out, i = literal, 0, "", 0
                # \( ... ) → %lld
                while i < len(key):
                    if key.startswith("\\(", i):
                        depth, i, start = 1, i + 2, i + 2
                        while depth:
                            depth += {"(": 1, ")": -1}.get(key[i], 0)
                            i += 1
                        # 문자열 변수는 %@, 나머지(숫자)는 %lld
                        out += "%@" if key[start:i - 1] in STRING_VARIABLES else "%lld"
                    else:
                        out += key[i]
                        i += 1
                keys.add(out)
    return keys


if __name__ == "__main__":
    if "--check" in sys.argv:
        missing = sorted(used_keys() - set(STRINGS))
        unused = sorted(set(STRINGS) - used_keys())
        for key in missing:
            print("표에 없음:", key)
        for key in unused:
            print("코드에 없음:", key)
        sys.exit(1 if missing else 0)
    (APP / "Localizable.xcstrings").write_text(catalog(STRINGS))
    (APP / "InfoPlist.xcstrings").write_text(catalog({"CFBundleDisplayName": "Bid Gomoku"}))
    print(f"{len(STRINGS)}개 문구를 썼습니다")
